import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';
import 'package:vibration/vibration_presets.dart';

import '../theme/apple_palette.dart';

/// Lab Task 4 (Week 12): Device Vibration & Haptic Feedback.
///
/// Demonstrates:
/// 1. Checking device vibrator capabilities (`hasVibrator`, `hasAmplitudeControl`,
///    `hasCustomVibrationsSupport`)
/// 2. Triggering native tactile feedback via Flutter's `HapticFeedback`
///    (light, medium, heavy, selectionClick, vibrate)
/// 3. Custom motor vibration durations and amplitudes via the `vibration` package
/// 4. Custom pulse rhythm patterns (`[wait, vibrate, ...]`) and `VibrationPreset`s
/// 5. Stopping active vibration loops safely with `Vibration.cancel()`
class HapticsVibrationPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final bool embedded;
  final Future<({bool hasVibrator, bool hasAmplitude, bool hasCustom})>
      Function()? capabilityChecker;

  const HapticsVibrationPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.embedded = false,
    this.capabilityChecker,
  });

  @override
  State<HapticsVibrationPage> createState() => _HapticsVibrationPageState();
}

class _HapticsVibrationPageState extends State<HapticsVibrationPage> {
  bool? _hasVibrator;
  bool? _hasAmplitudeControl;
  bool? _hasCustomSupport;

  int _durationMs = 400;
  int _amplitude = 180;
  String _lastEvent =
      'Tap any control below to feel tactile or motor feedback.';

  @override
  void initState() {
    super.initState();
    _checkCapabilities();
  }

  Future<void> _checkCapabilities() async {
    try {
      final bool hasVib;
      final bool hasAmp;
      final bool hasCustom;
      if (widget.capabilityChecker != null) {
        final caps = await widget.capabilityChecker!();
        hasVib = caps.hasVibrator;
        hasAmp = caps.hasAmplitude;
        hasCustom = caps.hasCustom;
      } else {
        hasVib = await Vibration.hasVibrator();
        hasAmp = await Vibration.hasAmplitudeControl();
        hasCustom = await Vibration.hasCustomVibrationsSupport();
      }

      if (!mounted) return;
      setState(() {
        _hasVibrator = hasVib;
        _hasAmplitudeControl = hasAmp;
        _hasCustomSupport = hasCustom;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasVibrator = false;
        _hasAmplitudeControl = false;
        _hasCustomSupport = false;
      });
    }
  }

  Future<void> _triggerHaptic(
    String name,
    Future<void> Function() action,
  ) async {
    _setEvent('Triggered native $name');
    try {
      await action();
    } catch (_) {}
  }

  Future<void> _vibrateCustomDuration() async {
    try {
      if (_hasVibrator == false) {
        _setEvent('No vibrator hardware detected on this device.');
        return;
      }

      if (_hasAmplitudeControl == true) {
        await Vibration.vibrate(
          duration: _durationMs,
          amplitude: _amplitude,
        );
        _setEvent(
          'Custom motor pulse: ${_durationMs}ms at amplitude $_amplitude/255',
        );
      } else {
        await Vibration.vibrate(duration: _durationMs);
        _setEvent('Custom motor pulse: ${_durationMs}ms (default amplitude)');
      }
    } catch (e) {
      _setEvent('Vibration error: $e');
    }
  }

  Future<void> _vibratePattern({
    required String label,
    required List<int> pattern,
    List<int> intensities = const [],
  }) async {
    try {
      if (_hasVibrator == false) {
        _setEvent('No vibrator hardware detected on this device.');
        return;
      }

      if (_hasAmplitudeControl == true && intensities.isNotEmpty) {
        await Vibration.vibrate(pattern: pattern, intensities: intensities);
      } else {
        await Vibration.vibrate(pattern: pattern);
      }
      _setEvent('Playing pattern: $label (${pattern.join(", ")} ms)');
    } catch (e) {
      _setEvent('Pattern error: $e');
    }
  }

  Future<void> _vibratePreset(String label, VibrationPreset preset) async {
    try {
      if (_hasVibrator == false) {
        _setEvent('No vibrator hardware detected on this device.');
        return;
      }
      await Vibration.vibrate(preset: preset);
      _setEvent('Playing built-in preset: $label');
    } catch (e) {
      _setEvent('Preset error: $e');
    }
  }

  Future<void> _cancelVibration() async {
    _setEvent('Cancelled active motor vibration.');
    try {
      await Vibration.cancel();
    } catch (_) {}
  }

  void _setEvent(String message) {
    if (!mounted) return;
    setState(() => _lastEvent = message);
  }

  @override
  void dispose() {
    try {
      unawaited(Vibration.cancel().catchError((_) {}));
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    final content = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, widget.embedded ? 4 : 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStatusBanner(palette),
          const SizedBox(height: 14),
          _buildCapabilitiesCard(palette),
          const SizedBox(height: 14),
          _buildNativeHapticsCard(palette),
          const SizedBox(height: 14),
          _buildCustomMotorCard(palette),
          const SizedBox(height: 14),
          _buildPatternsCard(palette),
        ],
      ),
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      appBar: AppBar(
        backgroundColor: palette.groupedBackground,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Vibration & Haptics',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: palette.primaryText,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Re-check Hardware',
            icon: Icon(CupertinoIcons.refresh, color: palette.accentBlue),
            onPressed: _checkCapabilities,
          ),
          IconButton(
            tooltip: widget.isDarkMode ? 'Light Mode' : 'Dark Mode',
            icon: Icon(
              widget.isDarkMode
                  ? CupertinoIcons.sun_max_fill
                  : CupertinoIcons.moon_fill,
              color: palette.primaryText,
            ),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildCard(ApplePalette palette, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.separator, width: 0.6),
      ),
      child: child,
    );
  }

  Widget _buildStatusBanner(ApplePalette palette) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.systemOrange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.systemOrange.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.systemOrange.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              CupertinoIcons.device_phone_portrait,
              color: palette.systemOrange,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tactile Feedback Status',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _lastEvent,
                  key: const Key('haptics_status_text'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilitiesCard(ApplePalette palette) {
    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Device Vibrator Capabilities',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryText,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Re-check Hardware',
                icon: Icon(
                  CupertinoIcons.refresh,
                  size: 18,
                  color: palette.accentBlue,
                ),
                onPressed: _checkCapabilities,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildCapabilityChip(palette, 'Vibrator Motor', _hasVibrator),
              _buildCapabilityChip(
                palette,
                'Amplitude Control',
                _hasAmplitudeControl,
              ),
              _buildCapabilityChip(
                palette,
                'Custom Patterns',
                _hasCustomSupport,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilityChip(
    ApplePalette palette,
    String label,
    bool? supported,
  ) {
    final String status =
        supported == null ? 'Checking...' : (supported ? 'Yes' : 'No');
    final Color color = supported == null
        ? palette.secondaryText
        : (supported ? palette.systemGreen : palette.systemRed);
    final IconData icon = supported == null
        ? CupertinoIcons.hourglass
        : (supported
            ? CupertinoIcons.check_mark_circled_solid
            : CupertinoIcons.xmark_circle_fill);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            '$label: $status',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.primaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNativeHapticsCard(ApplePalette palette) {
    Widget button(String label, String callName, Future<void> Function() fn) {
      return OutlinedButton(
        onPressed: () => _triggerHaptic(callName, fn),
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.primaryText,
          backgroundColor: palette.secondarySurface,
          side: BorderSide(color: palette.separator, width: 0.8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      );
    }

    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Native Flutter HapticFeedback',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Subtle OS-level tactile clicks via flutter/services.dart (no plugin required):',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              button(
                'Light Impact',
                'HapticFeedback.lightImpact()',
                HapticFeedback.lightImpact,
              ),
              button(
                'Medium Impact',
                'HapticFeedback.mediumImpact()',
                HapticFeedback.mediumImpact,
              ),
              button(
                'Heavy Impact',
                'HapticFeedback.heavyImpact()',
                HapticFeedback.heavyImpact,
              ),
              button(
                'Selection Click',
                'HapticFeedback.selectionClick()',
                HapticFeedback.selectionClick,
              ),
              button(
                'Standard Vibrate',
                'HapticFeedback.vibrate()',
                HapticFeedback.vibrate,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomMotorCard(ApplePalette palette) {
    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Custom Motor Duration & Intensity',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(CupertinoIcons.timer, size: 18, color: palette.systemOrange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pulse Duration',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.primaryText,
                  ),
                ),
              ),
              Text(
                '$_durationMs ms',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.accentBlue,
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('haptics_duration_slider'),
            value: _durationMs.toDouble(),
            min: 100,
            max: 1500,
            divisions: 14,
            activeColor: palette.systemOrange,
            label: '$_durationMs ms',
            onChanged: (val) => setState(() => _durationMs = val.round()),
          ),
          Row(
            children: [
              Icon(CupertinoIcons.bolt_fill, size: 18, color: palette.accentBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Motor Amplitude (1–255)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.primaryText,
                  ),
                ),
              ),
              Text(
                '$_amplitude',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.accentBlue,
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('haptics_amplitude_slider'),
            value: _amplitude.toDouble(),
            min: 32,
            max: 255,
            divisions: 14,
            activeColor: palette.accentBlue,
            label: '$_amplitude',
            onChanged: (val) => setState(() => _amplitude = val.round()),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _vibrateCustomDuration,
            style: FilledButton.styleFrom(
              backgroundColor: palette.systemOrange,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(CupertinoIcons.waveform_path),
            label: const Text(
              'Vibrate Custom Pulse',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatternsCard(ApplePalette palette) {
    Widget patternChip({
      required IconData icon,
      required Color iconColor,
      required String label,
      required VoidCallback onPressed,
    }) {
      return ActionChip(
        avatar: Icon(icon, size: 16, color: iconColor),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.primaryText,
          ),
        ),
        backgroundColor: palette.secondarySurface,
        side: BorderSide(color: palette.separator, width: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onPressed: onPressed,
      );
    }

    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Custom Pulse Patterns & Presets',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pattern arrays alternate [waitMs, vibrateMs, waitMs, vibrateMs...]:',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              patternChip(
                icon: CupertinoIcons.bell_fill,
                iconColor: palette.systemOrange,
                label: 'Double Alert',
                onPressed: () => _vibratePattern(
                  label: 'Double Alert',
                  pattern: const [0, 150, 100, 150],
                  intensities: const [0, 220, 0, 255],
                ),
              ),
              patternChip(
                icon: CupertinoIcons.heart_fill,
                iconColor: palette.systemRed,
                label: 'Heartbeat',
                onPressed: () => _vibratePattern(
                  label: 'Heartbeat',
                  pattern: const [0, 120, 120, 220, 450, 120, 120, 220],
                  intensities: const [0, 180, 0, 255, 0, 180, 0, 255],
                ),
              ),
              patternChip(
                icon: CupertinoIcons.exclamationmark_triangle_fill,
                iconColor: palette.systemPurple,
                label: 'SOS Morse',
                onPressed: () => _vibratePattern(
                  label: 'SOS Morse',
                  pattern: const [
                    0,
                    120,
                    80,
                    120,
                    80,
                    120,
                    200,
                    350,
                    80,
                    350,
                    80,
                    350,
                    200,
                    120,
                    80,
                    120,
                    80,
                    120,
                  ],
                ),
              ),
              patternChip(
                icon: CupertinoIcons.check_mark_circled_solid,
                iconColor: palette.systemGreen,
                label: 'Quick Success Preset',
                onPressed: () => _vibratePreset(
                  'quickSuccessAlert',
                  VibrationPreset.quickSuccessAlert,
                ),
              ),
              patternChip(
                icon: CupertinoIcons.waveform,
                iconColor: palette.accentBlue,
                label: 'Progressive Buzz',
                onPressed: () => _vibratePreset(
                  'progressiveBuzz',
                  VibrationPreset.progressiveBuzz,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _cancelVibration,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.systemRed,
              side: BorderSide(color: palette.systemRed.withValues(alpha: 0.4)),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(CupertinoIcons.stop_circle),
            label: const Text(
              'Stop / Cancel Vibration',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
