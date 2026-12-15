import 'dart:async';
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/cloud_record.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/apple_palette.dart';

/// Real-time Cloud Firestore CRUD feed screen (Lab Task 2 Option B)
/// displaying the authenticated user's UID, live stream records, and
/// Create / Read / Update / Delete controls with async loading & error handling.
class CloudFeedPage extends StatefulWidget {
  final User user;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  const CloudFeedPage({
    super.key,
    required this.user,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.authService,
    this.firestoreService,
  });

  @override
  State<CloudFeedPage> createState() => _CloudFeedPageState();
}

class _CloudFeedPageState extends State<CloudFeedPage> {
  String _selectedCategory = 'All';
  String? _deletingId;
  bool _isSigningOut = false;
  int _streamRetryKey = 0;

  String? _toastMessage;
  bool _toastIsError = false;
  Timer? _toastTimer;

  AuthService get _authService => widget.authService ?? AuthService();
  FirestoreService get _firestoreService =>
      widget.firestoreService ?? FirestoreService();

  @override
  void dispose() {
    _toastTimer?.cancel();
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

  Future<void> _copyUid() async {
    HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: widget.user.uid));
    _showPill('Firebase UID copied');
  }

  Future<void> _editDisplayName() async {
    final palette = ApplePalette(widget.isDarkMode);
    final controller = TextEditingController(
      text: widget.user.displayName ?? '',
    );

    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Update Display Name'),
        content: Column(
          children: [
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: controller,
              placeholder: 'Your name',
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    final nextName = controller.text.trim();
    controller.dispose();
    if (confirmed != true || nextName.isEmpty) return;

    try {
      await _authService.updateDisplayName(nextName);
      if (mounted) setState(() {});
      _showPill('Display name updated');
    } catch (e) {
      _showPill('Failed to update name: $e', isError: true);
    }
  }

  Future<void> _confirmSignOut() async {
    HapticFeedback.lightImpact();
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
          'You will return immediately to the Firebase Authentication screen.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    setState(() => _isSigningOut = true);
    try {
      await _authService.signOut();
    } catch (e) {
      if (mounted) {
        setState(() => _isSigningOut = false);
        _showPill('Sign out error: $e', isError: true);
      }
    }
  }

  Future<void> _openRecordEditor({CloudGeoRecord? existing}) async {
    HapticFeedback.mediumImpact();
    final palette = ApplePalette(widget.isDarkMode);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _RecordEditorSheet(
        palette: palette,
        user: widget.user,
        firestoreService: _firestoreService,
        existing: existing,
      ),
    );

    if (result != null && mounted) {
      _showPill(result);
    }
  }

  Future<void> _confirmDeleteRecord(CloudGeoRecord record) async {
    HapticFeedback.lightImpact();
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete Firestore Record?'),
        content: Text(
          'Permanently delete "${record.title}" from Cloud Firestore?',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _deletingId = record.id);
    try {
      await _firestoreService.deleteRecord(record.id);
      _showPill('Record deleted from Firestore');
    } catch (e) {
      _showPill(FirestoreService.friendlyFirestoreError(e), isError: true);
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  Color _categoryColor(ApplePalette palette, String category) {
    switch (category) {
      case 'GeoPhoto':
        return palette.accentBlue;
      case 'Campus':
        return palette.systemGreen;
      case 'Budget':
        return palette.systemOrange;
      default:
        return palette.systemPurple;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);
    final displayName =
        (widget.user.displayName?.trim().isNotEmpty == true)
            ? widget.user.displayName!.trim()
            : 'Authenticated User';

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              // Apple Large Title Bar
              SliverAppBar(
                expandedHeight: 104,
                pinned: true,
                stretch: true,
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor: palette.groupedBackground.withValues(alpha: 0.92),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 14),
                  title: Text(
                    'Cloud Feed',
                    style: TextStyle(
                      color: palette.primaryText,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _openRecordEditor(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: palette.accentBlue,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.add,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: CupertinoButton(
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
                  ),
                ],
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Authenticated User + Firebase UID Card
                    _buildAccountCard(palette, displayName),
                    const SizedBox(height: 14),

                    // Category Filter Pills
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          for (final cat in [
                            'All',
                            ...CloudGeoRecord.categories,
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedCategory = cat);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedCategory == cat
                                        ? palette.accentBlue
                                        : palette.cardSurface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: _selectedCategory == cat
                                          ? palette.accentBlue
                                          : palette.separator,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Text(
                                    cat,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _selectedCategory == cat
                                          ? Colors.white
                                          : palette.primaryText,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Real-Time Cloud Firestore StreamBuilder
                    StreamBuilder<List<CloudGeoRecord>>(
                      key: ValueKey('firestore_stream_$_streamRetryKey'),
                      stream: _firestoreService.watchUserRecords(widget.user.uid),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return _buildLoadingCard(palette);
                        }

                        if (snapshot.hasError) {
                          return _buildErrorCard(
                            palette,
                            FirestoreService.friendlyFirestoreError(
                              snapshot.error!,
                            ),
                          );
                        }

                        final allRecords = snapshot.data ?? [];
                        final filtered = _selectedCategory == 'All'
                            ? allRecords
                            : allRecords
                                .where((r) => r.category == _selectedCategory)
                                .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Live Stream Header Row
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: palette.systemGreen,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Firestore Live Stream (${FirestoreService.collectionName})',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: palette.secondaryText,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${filtered.length} record${filtered.length == 1 ? '' : 's'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accentBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),

                            if (filtered.isEmpty)
                              _buildEmptyStateCard(
                                palette,
                                isFiltered: _selectedCategory != 'All',
                              )
                            else
                              for (final record in filtered) ...[
                                _buildRecordCard(palette, record),
                                const SizedBox(height: 12),
                              ],
                          ],
                        );
                      },
                    ),
                  ]),
                ),
              ),
            ],
          ),

          // Floating Pill Toast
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

          // Bottom Quick Add Bar
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => _openRecordEditor(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentBlue,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(CupertinoIcons.cloud_upload_fill, size: 19),
                label: const Text(
                  'New Firestore Record',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(ApplePalette palette, String displayName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.separator, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.systemGreen.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.person_crop_circle_badge_checkmark,
                  color: palette.systemGreen,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: palette.primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: _editDisplayName,
                          child: Icon(
                            CupertinoIcons.pencil,
                            size: 14,
                            color: palette.accentBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.user.email ?? 'Signed-in User',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                color: palette.systemRed.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                onPressed: _isSigningOut ? null : _confirmSignOut,
                child: _isSigningOut
                    ? CupertinoActivityIndicator(color: palette.systemRed)
                    : Text(
                        'Sign Out',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.systemRed,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.secondarySurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  'UID',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: palette.secondaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    widget.user.uid,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _copyUid,
                  child: Icon(
                    CupertinoIcons.doc_on_doc,
                    size: 15,
                    color: palette.accentBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard(ApplePalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.separator, width: 0.5),
      ),
      child: Column(
        children: [
          CupertinoActivityIndicator(radius: 13, color: palette.accentBlue),
          const SizedBox(height: 14),
          Text(
            'Connecting to Cloud Firestore...',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Fetching live documents for your UID.',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(ApplePalette palette, String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: palette.systemRed.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        children: [
          Icon(
            CupertinoIcons.wifi_exclamationmark,
            size: 32,
            color: palette.systemRed,
          ),
          const SizedBox(height: 10),
          Text(
            'Firestore Sync Error',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: palette.secondaryText,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            color: palette.accentBlue,
            borderRadius: BorderRadius.circular(12),
            onPressed: () => setState(() => _streamRetryKey++),
            child: const Text(
              'Retry Connection',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateCard(ApplePalette palette, {required bool isFiltered}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.separator, width: 0.5),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.accentBlue.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              CupertinoIcons.cloud,
              size: 28,
              color: palette.accentBlue,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isFiltered
                ? 'No Records in "$_selectedCategory"'
                : 'No Cloud Records Yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isFiltered
                ? 'Switch to All or create a new record in this category.'
                : 'Tap "New Firestore Record" below or sync a captured photo from the GeoPhoto tab.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: palette.secondaryText,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(ApplePalette palette, CloudGeoRecord record) {
    final badgeColor = _categoryColor(palette, record.category);
    final isDeleting = _deletingId == record.id;

    return GestureDetector(
      onTap: () => _openRecordEditor(existing: record),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.separator, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Category badge + Edit & Delete actions
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    record.category,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    record.formattedUpdatedAt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.secondaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.all(6),
                  minimumSize: Size.zero,
                  onPressed: isDeleting
                      ? null
                      : () => _openRecordEditor(existing: record),
                  child: Icon(
                    CupertinoIcons.pencil_circle_fill,
                    size: 22,
                    color: palette.accentBlue,
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.all(6),
                  minimumSize: Size.zero,
                  onPressed: isDeleting
                      ? null
                      : () => _confirmDeleteRecord(record),
                  child: isDeleting
                      ? CupertinoActivityIndicator(color: palette.systemRed)
                      : Icon(
                          CupertinoIcons.trash_circle_fill,
                          size: 22,
                          color: palette.systemRed,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Title
            Text(
              record.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: palette.primaryText,
              ),
            ),

            // Note / Description
            if (record.note.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                record.note,
                style: TextStyle(
                  fontSize: 14,
                  color: palette.primaryText.withValues(alpha: 0.85),
                  height: 1.35,
                ),
              ),
            ],

            // Metadata chips: Location, GPS, Local photo ref, Doc ID
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (record.locationLabel.isNotEmpty)
                  _buildMetaChip(
                    palette,
                    CupertinoIcons.placemark_fill,
                    record.locationLabel,
                  ),
                if (record.latitude != null && record.longitude != null)
                  _buildMetaChip(
                    palette,
                    CupertinoIcons.location_fill,
                    '${record.latitude!.toStringAsFixed(4)}, ${record.longitude!.toStringAsFixed(4)}',
                  ),
                if (record.localImageRef.isNotEmpty)
                  _buildMetaChip(
                    palette,
                    CupertinoIcons.photo_fill,
                    record.localImageRef,
                  ),
                _buildMetaChip(
                  palette,
                  CupertinoIcons.doc_text,
                  'ID: ${record.id.length > 10 ? '${record.id.substring(0, 10)}...' : record.id}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaChip(ApplePalette palette, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.secondarySurface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: palette.secondaryText),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: palette.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet supporting both Create and Update operations on Cloud Firestore.
class _RecordEditorSheet extends StatefulWidget {
  final ApplePalette palette;
  final User user;
  final FirestoreService firestoreService;
  final CloudGeoRecord? existing;

  const _RecordEditorSheet({
    required this.palette,
    required this.user,
    required this.firestoreService,
    this.existing,
  });

  @override
  State<_RecordEditorSheet> createState() => _RecordEditorSheetState();
}

class _RecordEditorSheetState extends State<_RecordEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _locationController;
  late String _category;
  double? _latitude;
  double? _longitude;
  late String _localImageRef;

  bool _isSaving = false;
  bool _isFetchingGps = false;
  String? _errorText;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _noteController = TextEditingController(text: e?.note ?? '');
    _locationController = TextEditingController(text: e?.locationLabel ?? '');
    _category = e?.category ?? CloudGeoRecord.categories.first;
    _latitude = e?.latitude;
    _longitude = e?.longitude;
    _localImageRef = e?.localImageRef ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _attachCurrentGps() async {
    setState(() {
      _isFetchingGps = true;
      _errorText = null;
    });
    try {
      final status = await Permission.locationWhenInUse.request();
      if (!status.isGranted) {
        setState(() => _errorText = 'Location permission denied. Record can still save without GPS.');
        return;
      }
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        setState(() => _errorText = 'Device GPS is turned off.');
        return;
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos != null && mounted) {
        setState(() {
          _latitude = pos!.latitude;
          _longitude = pos.longitude;
        });
      } else if (mounted) {
        setState(() => _errorText = 'Could not obtain GPS coordinates right now.');
      }
    } catch (e) {
      if (mounted) setState(() => _errorText = 'GPS error: $e');
    } finally {
      if (mounted) setState(() => _isFetchingGps = false);
    }
  }

  Future<void> _saveRecord() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final record = CloudGeoRecord(
      id: widget.existing?.id ?? '',
      uid: widget.user.uid,
      authorEmail: widget.user.email ?? '',
      authorName: widget.user.displayName?.trim().isNotEmpty == true
          ? widget.user.displayName!.trim()
          : (widget.user.email ?? 'Student'),
      title: _titleController.text.trim(),
      category: _category,
      note: _noteController.text.trim(),
      locationLabel: _locationController.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      localImageRef: _localImageRef,
    );

    try {
      if (_isEditing) {
        await widget.firestoreService.updateRecord(record);
        if (mounted) Navigator.of(context).pop('Record updated in Firestore');
      } else {
        await widget.firestoreService.createRecord(record);
        if (mounted) Navigator.of(context).pop('Record saved to Firestore');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = FirestoreService.friendlyFirestoreError(e);
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.separator,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Firestore Record' : 'New Firestore Record',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.primaryText,
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    child: Icon(
                      CupertinoIcons.xmark_circle_fill,
                      color: palette.secondaryText,
                      size: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Category chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in CloudGeoRecord.categories)
                    ChoiceChip(
                      label: Text(cat),
                      selected: _category == cat,
                      onSelected: _isSaving
                          ? null
                          : (_) => setState(() => _category = cat),
                      selectedColor: palette.accentBlue,
                      backgroundColor: palette.secondarySurface,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _category == cat
                            ? Colors.white
                            : palette.primaryText,
                      ),
                      side: BorderSide.none,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Title input
              TextFormField(
                controller: _titleController,
                enabled: !_isSaving,
                style: TextStyle(color: palette.primaryText, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Title *',
                  hintText: 'e.g. UPM Library Lunch RM 12.50',
                  labelStyle: TextStyle(color: palette.secondaryText),
                  hintStyle: TextStyle(color: palette.secondaryText),
                  filled: true,
                  fillColor: palette.secondarySurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Title is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Location / Tag input
              TextFormField(
                controller: _locationController,
                enabled: !_isSaving,
                style: TextStyle(color: palette.primaryText, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Location / Tag (Optional)',
                  hintText: 'e.g. FCSIT Block A, Serdang',
                  labelStyle: TextStyle(color: palette.secondaryText),
                  hintStyle: TextStyle(color: palette.secondaryText),
                  filled: true,
                  fillColor: palette.secondarySurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Notes input
              TextFormField(
                controller: _noteController,
                enabled: !_isSaving,
                maxLines: 3,
                style: TextStyle(color: palette.primaryText, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Details / Notes',
                  hintText: 'Add description, expense notes, or sensor details...',
                  labelStyle: TextStyle(color: palette.secondaryText),
                  hintStyle: TextStyle(color: palette.secondaryText),
                  filled: true,
                  fillColor: palette.secondarySurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Optional GPS row
              Row(
                children: [
                  Expanded(
                    child: Text(
                      (_latitude != null && _longitude != null)
                          ? 'GPS: ${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}'
                          : 'No GPS coordinates attached',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    color: palette.secondarySurface,
                    borderRadius: BorderRadius.circular(10),
                    onPressed: (_isSaving || _isFetchingGps)
                        ? null
                        : _attachCurrentGps,
                    child: _isFetchingGps
                        ? CupertinoActivityIndicator(color: palette.accentBlue)
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.location_fill,
                                size: 13,
                                color: palette.accentBlue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Attach GPS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentBlue,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),

              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.systemRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorText!,
                    style: TextStyle(fontSize: 12, color: palette.systemRed),
                  ),
                ),
              ],
              const SizedBox(height: 16),

              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveRecord,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentBlue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: palette.accentBlue.withValues(
                      alpha: 0.55,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _isSaving
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : Icon(
                          _isEditing
                              ? CupertinoIcons.checkmark_alt_circle_fill
                              : CupertinoIcons.cloud_upload_fill,
                          size: 19,
                        ),
                  label: Text(
                    _isSaving
                        ? (_isEditing ? 'Updating...' : 'Saving to Cloud...')
                        : (_isEditing
                              ? 'Update Record'
                              : 'Save to Cloud Firestore'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
