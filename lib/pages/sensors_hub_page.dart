import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/apple_palette.dart';
import 'haptics_vibration_page.dart';
import 'pedometer_page.dart';

/// Lab Task 4 Hub combining Week 12 (`HapticsVibrationPage`) and
/// Week 13 (`PedometerPage`) under a single clean `Sensors` bottom-bar tab.
///
/// Only the active segment is mounted so switching segments immediately calls
/// `dispose()` on the inactive page to cancel vibrations or sensor streams.
class SensorsHubPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const SensorsHubPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  State<SensorsHubPage> createState() => _SensorsHubPageState();
}

class _SensorsHubPageState extends State<SensorsHubPage> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sensors',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: palette.primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lab Task 4 • Haptics & Step Counter',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.separator, width: 0.6),
                    ),
                    child: IconButton(
                      tooltip: widget.isDarkMode ? 'Light Mode' : 'Dark Mode',
                      icon: Icon(
                        widget.isDarkMode
                            ? CupertinoIcons.sun_max_fill
                            : CupertinoIcons.moon_fill,
                        color: palette.primaryText,
                        size: 20,
                      ),
                      onPressed: widget.onToggleTheme,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _selectedSegment,
                backgroundColor: palette.secondarySurface,
                thumbColor: palette.cardSurface,
                children: {
                  0: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Haptics & Vibration',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryText,
                      ),
                    ),
                  ),
                  1: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Step Counter',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryText,
                      ),
                    ),
                  ),
                },
                onValueChanged: (value) {
                  if (value == null || value == _selectedSegment) return;
                  HapticFeedback.selectionClick();
                  setState(() => _selectedSegment = value);
                },
              ),
            ),
            Expanded(
              child: _selectedSegment == 0
                  ? HapticsVibrationPage(
                      isDarkMode: widget.isDarkMode,
                      onToggleTheme: widget.onToggleTheme,
                      embedded: true,
                    )
                  : PedometerPage(
                      isDarkMode: widget.isDarkMode,
                      onToggleTheme: widget.onToggleTheme,
                      embedded: true,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
