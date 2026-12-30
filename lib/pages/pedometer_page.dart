import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

import '../theme/apple_palette.dart';

/// Lightweight public reading types so [PedometerPage] can be deterministically
/// tested without invoking private `pedometer` plugin constructors.
typedef StepReading = ({int steps, DateTime timeStamp});
typedef PedestrianReading = ({String status, DateTime timeStamp});

/// Lab Task 4 (Week 13): Step Counter Sensor.
///
/// Demonstrates:
/// 1. Requesting runtime `ACTIVITY_RECOGNITION` / Motion permission via
///    `permission_handler`
/// 2. Subscribing to `Pedometer.stepCountStream` for hardware step counting
///    since device boot
/// 3. Calculating live session steps using a baseline delta + Reset Session button
/// 4. Subscribing to `Pedometer.pedestrianStatusStream` (`walking` vs `stopped`)
/// 5. Handling sensor unavailability gracefully & cancelling `StreamSubscription`s
///    in `dispose()`
class PedometerPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final bool embedded;
  final Future<PermissionStatus> Function()? permissionRequester;
  final Stream<StepReading>? stepStream;
  final Stream<PedestrianReading>? pedestrianStream;

  const PedometerPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.embedded = false,
    this.permissionRequester,
    this.stepStream,
    this.pedestrianStream,
  });

  @override
  State<PedometerPage> createState() => _PedometerPageState();
}

class _PedometerPageState extends State<PedometerPage> {
  StreamSubscription<StepReading>? _stepSubscription;
  StreamSubscription<PedestrianReading>? _statusSubscription;

  PermissionStatus? _permissionStatus;
  bool _isCheckingPermission = true;

  int? _stepsSinceBoot;
  int? _baselineSteps;
  DateTime? _lastStepTimestamp;

  String _pedestrianStatus = 'unknown';
  DateTime? _lastStatusTimestamp;

  String? _stepError;
  String? _statusError;

  @override
  void initState() {
    super.initState();
    _initPedometerWithPermission();
  }

  Permission get _targetPermission {
    if (!kIsWeb && Platform.isIOS) {
      return Permission.sensors;
    }
    return Permission.activityRecognition;
  }

  Future<void> _initPedometerWithPermission() async {
    setState(() {
      _isCheckingPermission = true;
      _stepError = null;
      _statusError = null;
    });

    if (kIsWeb && widget.permissionRequester == null) {
      if (!mounted) return;
      setState(() {
        _isCheckingPermission = false;
        _stepError = 'Hardware pedometer sensors are not supported on Web.';
      });
      return;
    }

    try {
      PermissionStatus status;
      if (widget.permissionRequester != null) {
        status = await widget.permissionRequester!();
      } else {
        status = await _targetPermission.status;
        if (!status.isGranted) {
          status = await _targetPermission.request();
        }
      }

      if (!mounted) return;
      setState(() {
        _permissionStatus = status;
        _isCheckingPermission = false;
      });

      if (status.isGranted) {
        _startListeningStreams();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCheckingPermission = false;
        _stepError = 'Permission check unavailable on this platform: $e';
      });
    }
  }

  void _startListeningStreams() {
    _cancelStreams();

    try {
      final stream = widget.stepStream ??
          Pedometer.stepCountStream.map(
            (event) => (steps: event.steps, timeStamp: event.timeStamp),
          );
      _stepSubscription = stream.listen(
        _onStepCount,
        onError: _onStepCountError,
        cancelOnError: false,
      );
    } catch (e) {
      setState(() => _stepError = 'Step Counter unavailable: $e');
    }

    try {
      final stream = widget.pedestrianStream ??
          Pedometer.pedestrianStatusStream.map(
            (event) => (status: event.status, timeStamp: event.timeStamp),
          );
      _statusSubscription = stream.listen(
        _onPedestrianStatusChanged,
        onError: _onPedestrianStatusError,
        cancelOnError: false,
      );
    } catch (e) {
      setState(() => _statusError = 'Pedestrian Status unavailable: $e');
    }
  }

  void _onStepCount(StepReading event) {
    if (!mounted) return;
    setState(() {
      _baselineSteps ??= event.steps;
      _stepsSinceBoot = event.steps;
      _lastStepTimestamp = event.timeStamp;
      _stepError = null;
    });
  }

  void _onStepCountError(Object error) {
    if (!mounted) return;
    setState(() {
      _stepError = 'Step Count not available ($error)';
    });
  }

  void _onPedestrianStatusChanged(PedestrianReading event) {
    if (!mounted) return;
    setState(() {
      _pedestrianStatus = event.status;
      _lastStatusTimestamp = event.timeStamp;
      _statusError = null;
    });
  }

  void _onPedestrianStatusError(Object error) {
    if (!mounted) return;
    setState(() {
      _pedestrianStatus = 'unknown';
      _statusError = 'Pedestrian Status not available ($error)';
    });
  }

  void _resetSessionCounter() {
    if (_stepsSinceBoot == null) return;
    setState(() {
      _baselineSteps = _stepsSinceBoot;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Session step counter reset to 0.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _cancelStreams() {
    _stepSubscription?.cancel();
    _stepSubscription = null;
    _statusSubscription?.cancel();
    _statusSubscription = null;
  }

  @override
  void dispose() {
    _cancelStreams();
    super.dispose();
  }

  int get _sessionSteps {
    if (_stepsSinceBoot == null || _baselineSteps == null) return 0;
    final diff = _stepsSinceBoot! - _baselineSteps!;
    return diff < 0 ? 0 : diff;
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return 'Waiting for sensor event...';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    final content = ListView(
      padding: EdgeInsets.fromLTRB(16, widget.embedded ? 4 : 12, 16, 28),
      children: [
        _buildPermissionCard(palette),
        const SizedBox(height: 14),
        _buildStepCounterCard(palette),
        const SizedBox(height: 14),
        _buildPedestrianStatusCard(palette),
      ],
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
          'Step Counter Sensor',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: palette.primaryText,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Re-check Permission & Streams',
            icon: Icon(CupertinoIcons.refresh, color: palette.accentBlue),
            onPressed: _initPedometerWithPermission,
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

  Widget _buildPermissionCard(ApplePalette palette) {
    final bool isGranted = _permissionStatus?.isGranted ?? false;
    final bool isPermanentlyDenied =
        _permissionStatus?.isPermanentlyDenied ?? false;

    final String statusText;
    final Color statusColor;
    if (_isCheckingPermission) {
      statusText = 'Checking...';
      statusColor = palette.secondaryText;
    } else if (isGranted) {
      statusText = 'Permission Granted';
      statusColor = palette.systemGreen;
    } else if (isPermanentlyDenied) {
      statusText = 'Permanently Denied';
      statusColor = palette.systemRed;
    } else if (_permissionStatus != null) {
      statusText = 'Permission Denied';
      statusColor = palette.systemOrange;
    } else {
      statusText = 'Unavailable';
      statusColor = palette.secondaryText;
    }

    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.shield_fill, color: statusColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Activity Recognition',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Uses permission_handler to request ACTIVITY_RECOGNITION (Android 10+) or Motion access (iOS) before listening to hardware sensors.',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          if (!isGranted && !_isCheckingPermission) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _initPedometerWithPermission,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.systemGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(
                    CupertinoIcons.check_mark_circled,
                    size: 18,
                  ),
                  label: const Text('Request Permission'),
                ),
                if (isPermanentlyDenied)
                  OutlinedButton.icon(
                    onPressed: openAppSettings,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.primaryText,
                      side: BorderSide(color: palette.separator),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.settings, size: 18),
                    label: const Text('Open App Settings'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepCounterCard(ApplePalette palette) {
    final estimatedMeters = (_sessionSteps * 0.75).toStringAsFixed(1);
    final estimatedKcal = (_sessionSteps * 0.04).toStringAsFixed(1);

    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.flame_fill,
                color: palette.systemGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Step Counter Stream',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryText,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed:
                    _stepsSinceBoot == null ? null : _resetSessionCounter,
                icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 16),
                label: const Text('Reset Session'),
              ),
            ],
          ),
          Divider(color: palette.separator, height: 18),
          if (_stepError != null)
            _buildSensorErrorNotice(palette, _stepError!)
          else ...[
            Center(
              child: Column(
                children: [
                  Text(
                    '$_sessionSteps',
                    key: const Key('pedometer_session_steps'),
                    style: TextStyle(
                      fontSize: 54,
                      fontWeight: FontWeight.w800,
                      color: palette.systemGreen,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Session Steps',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildMetricChip(
                  palette,
                  CupertinoIcons.power,
                  'Since Boot: ${_stepsSinceBoot ?? "--"}',
                ),
                _buildMetricChip(
                  palette,
                  CupertinoIcons.arrow_left_right,
                  'Est. Distance: $estimatedMeters m',
                ),
                _buildMetricChip(
                  palette,
                  CupertinoIcons.flame,
                  'Est. Burn: $estimatedKcal kcal',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Last Step Event: ${_formatTime(_lastStepTimestamp)}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.secondaryText),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPedestrianStatusCard(ApplePalette palette) {
    final bool isWalking = _pedestrianStatus == 'walking';
    final bool isStopped = _pedestrianStatus == 'stopped';

    final Color badgeColor = isWalking
        ? palette.systemGreen
        : (isStopped ? palette.accentBlue : palette.systemOrange);
    final IconData statusIcon = isWalking
        ? Icons.directions_walk
        : (isStopped ? Icons.accessibility_new : CupertinoIcons.question_circle);

    return _buildCard(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pedestrian Status Stream',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Real-time motion state emitted by Pedometer.pedestrianStatusStream:',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          const SizedBox(height: 14),
          if (_statusError != null)
            _buildSensorErrorNotice(palette, _statusError!)
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: badgeColor.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: badgeColor,
                    child: Icon(statusIcon, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pedestrianStatus.toUpperCase(),
                          key: const Key('pedestrian_status_label'),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Updated: ${_formatTime(_lastStatusTimestamp)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMetricChip(ApplePalette palette, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.secondarySurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: palette.systemGreen),
          const SizedBox(width: 5),
          Text(
            label,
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

  Widget _buildSensorErrorNotice(ApplePalette palette, String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.systemOrange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: palette.systemOrange.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sensors_off, color: palette.systemOrange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$message\n\nNote: Hardware step counters require a physical mobile device (most emulators do not include a hardware pedometer sensor).',
              style: TextStyle(fontSize: 12, color: palette.primaryText),
            ),
          ),
        ],
      ),
    );
  }
}
