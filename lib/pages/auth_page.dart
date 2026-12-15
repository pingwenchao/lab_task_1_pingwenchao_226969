import 'dart:async';
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../theme/apple_palette.dart';

/// Apple HIG styled Firebase Authentication gateway supporting
/// Email/Password Sign In, Registration, Password Reset, and clear error states.
class AuthPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final AuthService? authService;
  final bool firebaseReady;
  final String? firebaseInitError;

  const AuthPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.authService,
    this.firebaseReady = true,
    this.firebaseInitError,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _inlineError;
  String? _toastMessage;
  bool _toastIsError = false;
  Timer? _toastTimer;

  AuthService get _service => widget.authService ?? AuthService();

  @override
  void dispose() {
    _toastTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showPill(String message, {bool isError = false}) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _toastMessage = message;
      _toastIsError = isError;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  Future<void> _submitAuth() async {
    if (!_formKey.currentState!.validate()) return;
    if (!widget.firebaseReady) {
      setState(() {
        _inlineError =
            widget.firebaseInitError ??
            'Firebase is not configured yet. Add android/app/google-services.json and rebuild.';
      });
      _showPill('Firebase configuration missing', isError: true);
      return;
    }

    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      if (_isRegisterMode) {
        await _service.registerWithEmail(
          email: email,
          password: password,
          displayName: _nameController.text.trim(),
        );
        _showPill('Account created! Signing you in...');
      } else {
        await _service.signInWithEmail(
          email: email,
          password: password,
        );
        _showPill('Signed in as $email');
      }
    } on FirebaseAuthException catch (e) {
      final friendly = AuthService.friendlyAuthError(e);
      if (mounted) {
        setState(() => _inlineError = friendly);
        _showPill(friendly, isError: true);
      }
    } catch (e) {
      final msg = 'Unexpected authentication error: $e';
      if (mounted) {
        setState(() => _inlineError = msg);
        _showPill('Authentication failed', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showPasswordResetDialog() async {
    if (!widget.firebaseReady) {
      _showPill('Firebase configuration missing', isError: true);
      return;
    }

    final palette = ApplePalette(widget.isDarkMode);
    final resetController = TextEditingController(
      text: _emailController.text.trim(),
    );

    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          children: [
            const SizedBox(height: 6),
            const Text(
              'Enter your registered email to receive a Firebase password reset link.',
            ),
            const SizedBox(height: 12),
            CupertinoTextField(
              controller: resetController,
              keyboardType: TextInputType.emailAddress,
              placeholder: 'student@upm.edu.my',
              style: TextStyle(color: palette.primaryText),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send Link'),
          ),
        ],
      ),
    );

    final targetEmail = resetController.text.trim();
    resetController.dispose();

    if (confirmed != true || targetEmail.isEmpty) return;

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
    });
    try {
      await _service.sendPasswordResetEmail(targetEmail);
      _showPill('Password reset link sent to $targetEmail');
    } on FirebaseAuthException catch (e) {
      final friendly = AuthService.friendlyAuthError(e);
      if (mounted) {
        setState(() => _inlineError = friendly);
        _showPill(friendly, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      body: Stack(
        children: [
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // Top row with app badge & theme toggle
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.cloud_fill,
                                  size: 14,
                                  color: palette.accentBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'SSW3401 Lab Task 2',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.accentBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: widget.onToggleTheme,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: palette.cardSurface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: palette.separator,
                                  width: 0.5,
                                ),
                              ),
                              child: Icon(
                                widget.isDarkMode
                                    ? CupertinoIcons.sun_max_fill
                                    : CupertinoIcons.moon_fill,
                                size: 18,
                                color: widget.isDarkMode
                                    ? palette.systemOrange
                                    : palette.accentBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Hero Brand Header
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: palette.accentBlue.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            CupertinoIcons.lock_shield_fill,
                            size: 34,
                            color: palette.accentBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'GeoPhoto Cloud',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: palette.primaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Firebase Auth + Real-Time Cloud Firestore CRUD',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: palette.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Setup warning if google-services.json is missing
                      if (!widget.firebaseReady) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: palette.systemOrange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: palette.systemOrange.withValues(alpha: 0.4),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                CupertinoIcons.exclamationmark_triangle_fill,
                                color: palette.systemOrange,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.firebaseInitError ??
                                      'Firebase not initialized. Place google-services.json in android/app/ and rebuild.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.primaryText,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Main Auth Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: palette.separator,
                            width: 0.5,
                          ),
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // iOS Sliding Segmented Control
                              CupertinoSlidingSegmentedControl<bool>(
                                groupValue: _isRegisterMode,
                                backgroundColor: palette.secondarySurface,
                                thumbColor: palette.cardSurface,
                                onValueChanged: _isSubmitting
                                    ? (_) {}
                                    : (val) {
                                        if (val == null) return;
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          _isRegisterMode = val;
                                          _inlineError = null;
                                        });
                                      },
                                children: {
                                  false: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      'Sign In',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: palette.primaryText,
                                      ),
                                    ),
                                  ),
                                  true: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      'Register',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: palette.primaryText,
                                      ),
                                    ),
                                  ),
                                },
                              ),
                              const SizedBox(height: 18),

                              // Display Name (Register Mode Only)
                              if (_isRegisterMode) ...[
                                _buildFieldLabel(palette, 'FULL NAME'),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _nameController,
                                  enabled: !_isSubmitting,
                                  textInputAction: TextInputAction.next,
                                  style: TextStyle(
                                    color: palette.primaryText,
                                    fontSize: 15,
                                  ),
                                  decoration: _fieldDecoration(
                                    palette: palette,
                                    hint: 'Enter your full name',
                                    icon: CupertinoIcons.person_fill,
                                  ),
                                  validator: (val) {
                                    if (_isRegisterMode &&
                                        (val == null || val.trim().isEmpty)) {
                                      return 'Please enter your display name';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                              ],

                              // Email Field
                              _buildFieldLabel(palette, 'EMAIL ADDRESS'),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _emailController,
                                enabled: !_isSubmitting,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                style: TextStyle(
                                  color: palette.primaryText,
                                  fontSize: 15,
                                ),
                                decoration: _fieldDecoration(
                                  palette: palette,
                                  hint: 'student@upm.edu.my',
                                  icon: CupertinoIcons.mail_solid,
                                ),
                                validator: (val) {
                                  final v = val?.trim() ?? '';
                                  if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                                    return 'Enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),

                              // Password Field
                              _buildFieldLabel(palette, 'PASSWORD'),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _passwordController,
                                enabled: !_isSubmitting,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submitAuth(),
                                style: TextStyle(
                                  color: palette.primaryText,
                                  fontSize: 15,
                                ),
                                decoration: _fieldDecoration(
                                  palette: palette,
                                  hint: 'Minimum 6 characters',
                                  icon: CupertinoIcons.lock_fill,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? CupertinoIcons.eye_fill
                                          : CupertinoIcons.eye_slash_fill,
                                      size: 18,
                                      color: palette.secondaryText,
                                    ),
                                    onPressed: () {
                                      setState(
                                        () => _obscurePassword = !_obscurePassword,
                                      );
                                    },
                                  ),
                                ),
                                validator: (val) {
                                  if (val == null || val.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),

                              // Forgot Password shortcut
                              if (!_isRegisterMode)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: CupertinoButton(
                                    padding: const EdgeInsets.only(
                                      top: 8,
                                      bottom: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    onPressed: _isSubmitting
                                        ? null
                                        : _showPasswordResetDialog,
                                    child: Text(
                                      'Forgot Password?',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: palette.accentBlue,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(height: 14),

                              // Inline friendly error box
                              if (_inlineError != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.systemRed.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: palette.systemRed.withValues(
                                        alpha: 0.35,
                                      ),
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        CupertinoIcons.exclamationmark_circle_fill,
                                        size: 17,
                                        color: palette.systemRed,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _inlineError!,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: palette.systemRed,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              // Submit Button with Loading Spinner
                              SizedBox(
                                height: 50,
                                child: ElevatedButton.icon(
                                  onPressed: _isSubmitting ? null : _submitAuth,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: palette.accentBlue,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: palette.accentBlue
                                        .withValues(alpha: 0.55),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: _isSubmitting
                                      ? const CupertinoActivityIndicator(
                                          color: Colors.white,
                                        )
                                      : Icon(
                                          _isRegisterMode
                                              ? CupertinoIcons.person_badge_plus_fill
                                              : CupertinoIcons.arrow_right_circle_fill,
                                          size: 20,
                                        ),
                                  label: Text(
                                    _isSubmitting
                                        ? (_isRegisterMode
                                              ? 'Creating Account...'
                                              : 'Signing In...')
                                        : (_isRegisterMode
                                              ? 'Create Account'
                                              : 'Sign In'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Subtle Info Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: palette.separator,
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              CupertinoIcons.checkmark_shield_fill,
                              size: 18,
                              color: palette.systemGreen,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Uses Firebase Auth authStateChanges() for instant reactive routing and persistent cloud sessions.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.secondaryText,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),

          // Floating Pill Notification
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            top: _toastMessage != null
                ? MediaQuery.of(context).padding.top + 10
                : -80,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: (_toastIsError
                                ? palette.systemRed
                                : const Color(0xFF1C1C1E))
                            .withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _toastIsError
                                ? CupertinoIcons.exclamationmark_circle_fill
                                : CupertinoIcons.checkmark_circle_fill,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _toastMessage ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(ApplePalette palette, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
        color: palette.secondaryText,
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required ApplePalette palette,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: palette.secondaryText, fontSize: 14),
      prefixIcon: Icon(icon, size: 18, color: palette.secondaryText),
      suffixIcon: suffix,
      filled: true,
      fillColor: palette.secondarySurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.systemRed, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.systemRed, width: 1.5),
      ),
    );
  }
}
