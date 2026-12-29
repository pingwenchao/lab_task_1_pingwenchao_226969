import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../theme/apple_palette.dart';

enum TtsPlaybackState { stopped, playing, paused }

/// Lab Task 3: Apple HIG Text-to-Speech (TTS) Studio.
///
/// Demonstrates:
/// 1. Initializing `FlutterTts` and binding lifecycle callbacks safely
/// 2. Accessible audio narration via `speak()`, `pause()`, and `stop()`
/// 3. Live Speech Rate, Voice Pitch, and Volume sliders
/// 4. Language / locale discovery and selection (`getLanguages` / `setLanguage`)
/// 5. Live word-by-word progress highlighting and preset scripts
/// 6. Proper resource cleanup in `dispose()` to stop playback immediately
class TtsPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final String? initialText;
  final bool showBackButton;

  const TtsPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.initialText,
    this.showBackButton = false,
  });

  @override
  State<TtsPage> createState() => _TtsPageState();
}

class _TtsPageState extends State<TtsPage> {
  static const String _defaultScript =
      'Welcome to SSW3401 Mobile Application Development. Text-to-Speech helps make mobile interfaces accessible for every user.';

  static const List<Map<String, String>> _sampleScripts = [
    {
      'label': 'Accessibility Welcome',
      'text': _defaultScript,
    },
    {
      'label': 'Quiz Narration',
      'text':
          'Question 1: Which method notifies Flutter that internal state has changed and triggers a UI rebuild? Option A: initState. Option B: setState.',
    },
    {
      'label': 'Navigation Alert',
      'text':
          'Your assignment data has been saved locally and synchronized with Cloud Firestore.',
    },
    {
      'label': 'Bahasa Melayu',
      'text':
          'Selamat datang ke makmal SSW3401 Pembangunan Aplikasi Mudah Alih.',
    },
  ];

  final FlutterTts _flutterTts = FlutterTts();
  late final TextEditingController _textController;

  TtsPlaybackState _ttsState = TtsPlaybackState.stopped;
  double _speechRate = 0.5;
  double _pitch = 1.0;
  double _volume = 1.0;

  List<String> _availableLanguages = ['en-US'];
  String _selectedLanguage = 'en-US';

  String _currentWord = '';
  int _highlightStart = 0;
  int _highlightEnd = 0;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialText?.trim();
    _textController = TextEditingController(
      text: (initial != null && initial.isNotEmpty) ? initial : _defaultScript,
    );
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(_pitch);
      await _flutterTts.setVolume(_volume);

      _flutterTts.setStartHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.playing;
          _statusMessage = null;
        });
      });

      _flutterTts.setCompletionHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
        });
      });

      _flutterTts.setCancelHandler(() {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
        });
      });

      _flutterTts.setPauseHandler(() {
        if (!mounted) return;
        setState(() => _ttsState = TtsPlaybackState.paused);
      });

      _flutterTts.setContinueHandler(() {
        if (!mounted) return;
        setState(() => _ttsState = TtsPlaybackState.playing);
      });

      _flutterTts.setProgressHandler(
        (String text, int start, int end, String word) {
          if (!mounted) return;
          setState(() {
            _currentWord = word;
            _highlightStart = start;
            _highlightEnd = end;
          });
        },
      );

      _flutterTts.setErrorHandler((dynamic msg) {
        if (!mounted) return;
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _statusMessage = 'TTS Engine Error: $msg';
        });
      });

      await _loadAvailableLanguages();
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'TTS initialization note: $e';
        });
      }
    }
  }

  Future<void> _loadAvailableLanguages() async {
    try {
      final dynamic result = await _flutterTts.getLanguages;
      if (result is List && result.isNotEmpty) {
        final langs = result
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        if (langs.isNotEmpty && mounted) {
          setState(() {
            _availableLanguages = langs;
            if (!langs.contains(_selectedLanguage)) {
              _selectedLanguage =
                  langs.contains('en-US') ? 'en-US' : langs.first;
            }
          });
          await _flutterTts.setLanguage(_selectedLanguage);
        }
      }
    } catch (_) {
      // Keep default ['en-US'] fallback when running without platform channel.
    }
  }

  Future<void> _speak([String? overrideText]) async {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Enter text to synthesize speech.')),
        );
      return;
    }

    HapticFeedback.selectionClick();
    try {
      await _flutterTts.setLanguage(_selectedLanguage);
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(_pitch);
      await _flutterTts.setVolume(_volume);
      await _flutterTts.speak(text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ttsState = TtsPlaybackState.stopped;
        _statusMessage = 'Could not start TTS: $e';
      });
    }
  }

  Future<void> _pause() async {
    HapticFeedback.selectionClick();
    try {
      final result = await _flutterTts.pause();
      if (result == 1 && mounted) {
        setState(() => _ttsState = TtsPlaybackState.paused);
      }
    } catch (_) {
      // Some platforms do not support pause; stop cleanly instead.
      await _stop();
    }
  }

  Future<void> _stop() async {
    HapticFeedback.selectionClick();
    try {
      await _flutterTts.stop();
    } catch (_) {
      // Ignore stop failures during teardown/tests.
    }
    if (mounted) {
      setState(() {
        _ttsState = TtsPlaybackState.stopped;
        _currentWord = '';
        _highlightStart = 0;
        _highlightEnd = 0;
      });
    }
  }

  Future<void> _updateSpeechRate(double rate) async {
    setState(() => _speechRate = rate);
    try {
      await _flutterTts.setSpeechRate(rate);
    } catch (_) {}
  }

  Future<void> _updatePitch(double pitch) async {
    setState(() => _pitch = pitch);
    try {
      await _flutterTts.setPitch(pitch);
    } catch (_) {}
  }

  Future<void> _updateVolume(double volume) async {
    setState(() => _volume = volume);
    try {
      await _flutterTts.setVolume(volume);
    } catch (_) {}
  }

  Future<void> _updateLanguage(String? language) async {
    if (language == null) return;
    setState(() => _selectedLanguage = language);
    try {
      await _flutterTts.setLanguage(language);
    } catch (_) {}
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      appBar: AppBar(
        backgroundColor: palette.groupedBackground,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: widget.showBackButton,
        title: Text(
          'Text-to-Speech',
          style: TextStyle(
            color: palette.primaryText,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip:
                widget.isDarkMode ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(
              widget.isDarkMode
                  ? CupertinoIcons.sun_max_fill
                  : CupertinoIcons.moon_fill,
              color: palette.accentBlue,
            ),
            onPressed: widget.onToggleTheme,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStatusBanner(palette),
              const SizedBox(height: 14),
              _buildScriptInputCard(palette),
              const SizedBox(height: 14),
              _buildAudioControlsCard(palette),
              const SizedBox(height: 14),
              _buildPresetAccessibilityCard(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({required ApplePalette palette, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.separator, width: 0.5),
      ),
      child: child,
    );
  }

  Widget _buildStatusBanner(ApplePalette palette) {
    final bool isSpeaking = _ttsState == TtsPlaybackState.playing;
    final bool isPaused = _ttsState == TtsPlaybackState.paused;

    final String stateLabel =
        isSpeaking ? 'SPEAKING' : (isPaused ? 'PAUSED' : 'READY');
    final Color stateColor = isSpeaking
        ? palette.systemGreen
        : (isPaused ? palette.systemOrange : palette.accentBlue);

    return _buildCard(
      palette: palette,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: stateColor.withValues(alpha: 0.14),
            child: Icon(
              isSpeaking
                  ? CupertinoIcons.waveform
                  : CupertinoIcons.speaker_2_fill,
              color: stateColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: stateColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        stateLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _currentWord.isNotEmpty
                            ? 'Word: "$_currentWord"'
                            : 'Accessible Speech Synthesizer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _statusMessage ??
                      'Adjust rate, pitch, volume, and language using flutter_tts.',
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
    );
  }

  Widget _buildScriptInputCard(ApplePalette palette) {
    final fullText = _textController.text;
    final hasValidHighlight = _ttsState == TtsPlaybackState.playing &&
        _highlightEnd > _highlightStart &&
        _highlightEnd <= fullText.length;

    return _buildCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Narration Text',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _textController,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: palette.primaryText, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Type or choose a script below to read aloud...',
              hintStyle: TextStyle(color: palette.secondaryText),
              filled: true,
              fillColor: palette.secondarySurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
          if (hasValidHighlight) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.secondarySurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.primaryText,
                    height: 1.4,
                  ),
                  children: [
                    TextSpan(text: fullText.substring(0, _highlightStart)),
                    TextSpan(
                      text: fullText.substring(_highlightStart, _highlightEnd),
                      style: TextStyle(
                        backgroundColor: Colors.amber.shade300,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                    TextSpan(text: fullText.substring(_highlightEnd)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _speak(),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentBlue,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(CupertinoIcons.play_fill, size: 16),
                label: const Text('Speak'),
              ),
              FilledButton.tonalIcon(
                onPressed:
                    _ttsState == TtsPlaybackState.playing ? _pause : null,
                icon: const Icon(CupertinoIcons.pause_fill, size: 16),
                label: const Text('Pause'),
              ),
              OutlinedButton.icon(
                onPressed:
                    _ttsState != TtsPlaybackState.stopped ? _stop : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.systemRed,
                ),
                icon: const Icon(CupertinoIcons.stop_fill, size: 16),
                label: const Text('Stop'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAudioControlsCard(ApplePalette palette) {
    return _buildCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Speech & Accessibility Controls',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey(_selectedLanguage),
            initialValue: _selectedLanguage,
            isExpanded: true,
            dropdownColor: palette.cardSurface,
            style: TextStyle(color: palette.primaryText, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Language / Locale',
              labelStyle: TextStyle(color: palette.secondaryText),
              prefixIcon: Icon(
                CupertinoIcons.globe,
                color: palette.accentBlue,
                size: 20,
              ),
              filled: true,
              fillColor: palette.secondarySurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            items: _availableLanguages
                .map(
                  (lang) => DropdownMenuItem<String>(
                    value: lang,
                    child: Text(lang, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _updateLanguage,
          ),
          const SizedBox(height: 14),
          _buildSliderControl(
            palette: palette,
            key: const Key('tts_speech_rate_slider'),
            icon: CupertinoIcons.speedometer,
            label: 'Speech Rate',
            valueText: '${_speechRate.toStringAsFixed(2)}x',
            value: _speechRate,
            min: 0.1,
            max: 1.0,
            divisions: 9,
            color: palette.accentBlue,
            onChanged: _updateSpeechRate,
          ),
          _buildSliderControl(
            palette: palette,
            key: const Key('tts_pitch_slider'),
            icon: CupertinoIcons.slider_horizontal_3,
            label: 'Voice Pitch',
            valueText: _pitch.toStringAsFixed(2),
            value: _pitch,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            color: palette.systemPurple,
            onChanged: _updatePitch,
          ),
          _buildSliderControl(
            palette: palette,
            key: const Key('tts_volume_slider'),
            icon: CupertinoIcons.volume_up,
            label: 'Volume',
            valueText: '${(_volume * 100).round()}%',
            value: _volume,
            min: 0.0,
            max: 1.0,
            divisions: 10,
            color: palette.systemGreen,
            onChanged: _updateVolume,
          ),
        ],
      ),
    );
  }

  Widget _buildSliderControl({
    required ApplePalette palette,
    required Key key,
    required IconData icon,
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.primaryText,
                ),
              ),
            ),
            Text(
              valueText,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        Slider(
          key: key,
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          activeColor: color,
          label: valueText,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildPresetAccessibilityCard(ApplePalette palette) {
    return _buildCard(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Quick Accessible Narration Presets',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a preset to load and speak it immediately:',
            style: TextStyle(fontSize: 12, color: palette.secondaryText),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sampleScripts.map((preset) {
              return ActionChip(
                backgroundColor: palette.secondarySurface,
                side: BorderSide.none,
                avatar: Icon(
                  CupertinoIcons.speaker_1_fill,
                  size: 15,
                  color: palette.accentBlue,
                ),
                label: Text(
                  preset['label']!,
                  style: TextStyle(color: palette.primaryText, fontSize: 13),
                ),
                onPressed: () {
                  final script = preset['text']!;
                  _textController.text = script;
                  setState(() {});
                  if (preset['label'] == 'Bahasa Melayu' &&
                      _availableLanguages.contains('ms-MY')) {
                    _updateLanguage('ms-MY');
                  }
                  _speak(script);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
