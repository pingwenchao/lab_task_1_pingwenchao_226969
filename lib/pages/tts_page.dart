import 'dart:async';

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
/// 2. Accessible audio narration via `speak()`, true position `pause()/resume()`, and `stop()`
/// 3. Live Speech Rate (`0.10x–1.00x`, mapped by `flutter_tts` to Android `0.2x–2.0x`),
///    Voice Pitch, and Volume sliders that re-apply immediately while speaking
/// 4. Language / locale discovery and selection (`getLanguages` / `setLanguage`)
/// 5. Reliable word-by-word yellow progress highlighting (native `onRangeStart`
///    with automatic rate-paced fallback for Android engines without range callbacks)
/// 6. Proper resource cleanup in `dispose()` to stop playback and cancel timers immediately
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

  static final RegExp _wordTokenPattern =
      RegExp(r'[\u4e00-\u9fff]|[A-Za-z0-9]+(?:'"'"r'[A-Za-z0-9]+)*');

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

  // Deterministic offset tracking so Pause/Resume & mid-speech rate updates
  // always continue from the current word even on Android TTS engines that
  // do not emit `onRangeStart` progress events.
  int _resumeCharOffset = 0;
  int _pausedCharOffset = 0;
  bool _isIntentionalPause = false;
  bool _isRestarting = false;
  bool _receivedNativeProgress = false;
  Timer? _fallbackProgressTimer;
  List<({int start, int end, String word})> _wordSpans = const [];
  int _fallbackWordIdx = 0;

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
      // Keep awaitSpeakCompletion false so stop() + speak() restarts are
      // never silently dropped by flutter_tts's `if (speaking) return` guard.
      await _flutterTts.awaitSpeakCompletion(false);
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
        if (_isIntentionalPause) {
          _isIntentionalPause = false;
          return;
        }
        if (_isRestarting) {
          _isRestarting = false;
          return;
        }
        _fallbackProgressTimer?.cancel();
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
          _resumeCharOffset = 0;
          _pausedCharOffset = 0;
        });
      });

      _flutterTts.setCancelHandler(() {
        if (!mounted) return;
        if (_isIntentionalPause) {
          _isIntentionalPause = false;
          return;
        }
        if (_isRestarting) {
          _isRestarting = false;
          return;
        }
        _fallbackProgressTimer?.cancel();
        setState(() {
          _ttsState = TtsPlaybackState.stopped;
          _currentWord = '';
          _highlightStart = 0;
          _highlightEnd = 0;
          _resumeCharOffset = 0;
          _pausedCharOffset = 0;
        });
      });

      _flutterTts.setPauseHandler(() {
        if (!mounted) return;
        _fallbackProgressTimer?.cancel();
        setState(() => _ttsState = TtsPlaybackState.paused);
      });

      _flutterTts.setContinueHandler(() {
        if (!mounted) return;
        setState(() => _ttsState = TtsPlaybackState.playing);
      });

      _flutterTts.setProgressHandler(
        (String text, int start, int end, String word) {
          if (!mounted) return;
          final fullText = _textController.text;
          _receivedNativeProgress = true;
          _fallbackProgressTimer?.cancel();

          final absStart = (_resumeCharOffset + start).clamp(0, fullText.length);
          final absEnd =
              (_resumeCharOffset + end).clamp(absStart, fullText.length);
          setState(() {
            _ttsState = TtsPlaybackState.playing;
            _currentWord = word;
            _highlightStart = absStart;
            _highlightEnd = absEnd;
          });
        },
      );

      _flutterTts.setErrorHandler((dynamic msg) {
        if (!mounted) return;
        _fallbackProgressTimer?.cancel();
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

  List<({int start, int end, String word})> _tokenizeWords(String text) {
    final spans = <({int start, int end, String word})>[];
    for (final match in _wordTokenPattern.allMatches(text)) {
      final token = match.group(0);
      if (token != null && token.isNotEmpty) {
        spans.add((start: match.start, end: match.end, word: token));
      }
    }
    return spans;
  }

  void _startFallbackWordTimer(String fullText, int startOffset) {
    _fallbackProgressTimer?.cancel();
    _wordSpans = _tokenizeWords(fullText);
    if (_wordSpans.isEmpty) return;

    int startIdx = _wordSpans.indexWhere((s) => s.start >= startOffset);
    if (startIdx < 0) startIdx = 0;
    _fallbackWordIdx = startIdx;

    // Immediately highlight the starting word so yellow feedback is instant.
    final first = _wordSpans[_fallbackWordIdx];
    _currentWord = first.word;
    _highlightStart = first.start;
    _highlightEnd = first.end;

    final int msPerWord = (320 / (_speechRate * 2.0)).clamp(90, 950).round();
    _fallbackProgressTimer = Timer.periodic(
      Duration(milliseconds: msPerWord),
      (timer) {
        if (!mounted ||
            _receivedNativeProgress ||
            _ttsState != TtsPlaybackState.playing) {
          timer.cancel();
          return;
        }
        if (_fallbackWordIdx + 1 >= _wordSpans.length) {
          timer.cancel();
          return;
        }
        _fallbackWordIdx++;
        final next = _wordSpans[_fallbackWordIdx];
        setState(() {
          _currentWord = next.word;
          _highlightStart = next.start;
          _highlightEnd = next.end;
        });
      },
    );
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

  void _safePlatformCall(Future<dynamic> Function() action) {
    unawaited(
      Future<void>(() async {
        try {
          await action();
        } catch (_) {
          // Safe on headless tests / devices lacking optional TTS commands.
        }
      }),
    );
  }

  void _speak([String? overrideText, bool resume = false]) {
    if (overrideText != null) {
      _textController.text = overrideText;
      _pausedCharOffset = 0;
    }

    final fullText = _textController.text.trim();
    if (fullText.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Enter text to synthesize speech.')),
        );
      return;
    }

    HapticFeedback.selectionClick();
    final rawText = _textController.text;
    int startOffset = resume ? _pausedCharOffset.clamp(0, rawText.length) : 0;
    if (startOffset >= rawText.length) {
      startOffset = 0;
    }
    final spokenSlice = rawText.substring(startOffset).trimLeft();
    final effectiveStart = rawText.length - spokenSlice.length;
    final sliceToSpeak =
        spokenSlice.isNotEmpty ? spokenSlice : rawText.trim();

    _isRestarting = _ttsState == TtsPlaybackState.playing;
    _isIntentionalPause = false;
    _receivedNativeProgress = false;
    _resumeCharOffset = spokenSlice.isNotEmpty ? effectiveStart : 0;

    setState(() {
      _ttsState = TtsPlaybackState.playing;
      _statusMessage = null;
      _startFallbackWordTimer(rawText, _resumeCharOffset);
    });

    // Queue stop -> config -> speak sequentially without blocking UI state.
    _safePlatformCall(() async {
      await _flutterTts.stop();
      _isRestarting = false;
      await _flutterTts.setLanguage(_selectedLanguage);
      await _flutterTts.setSpeechRate(_speechRate);
      await _flutterTts.setPitch(_pitch);
      await _flutterTts.setVolume(_volume);
      await _flutterTts.speak(sliceToSpeak);
    });
  }

  void _pause() {
    if (_ttsState != TtsPlaybackState.playing) return;
    HapticFeedback.selectionClick();
    _fallbackProgressTimer?.cancel();
    final rawLen = _textController.text.length;
    _pausedCharOffset = _highlightStart.clamp(0, rawLen);
    _isIntentionalPause = true;
    _isRestarting = false;

    setState(() {
      _ttsState = TtsPlaybackState.paused;
    });

    // Stop native playback cleanly; `_pausedCharOffset` guarantees resuming
    // from the exact paused word on every Android TTS engine.
    _safePlatformCall(() => _flutterTts.stop());
  }

  void _stop() {
    HapticFeedback.selectionClick();
    _fallbackProgressTimer?.cancel();
    _isIntentionalPause = false;
    _isRestarting = false;
    _resumeCharOffset = 0;
    _pausedCharOffset = 0;

    setState(() {
      _ttsState = TtsPlaybackState.stopped;
      _currentWord = '';
      _highlightStart = 0;
      _highlightEnd = 0;
    });

    _safePlatformCall(() => _flutterTts.stop());
  }

  void _updateSpeechRate(double rate) {
    setState(() => _speechRate = rate);
    _safePlatformCall(() => _flutterTts.setSpeechRate(rate));
  }

  void _updatePitch(double pitch) {
    setState(() => _pitch = pitch);
    _safePlatformCall(() => _flutterTts.setPitch(pitch));
  }

  void _updateVolume(double volume) {
    setState(() => _volume = volume);
    _safePlatformCall(() => _flutterTts.setVolume(volume));
  }

  void _applySettingWhilePlaying(double _) {
    if (_ttsState == TtsPlaybackState.playing) {
      _pausedCharOffset = _highlightStart.clamp(0, _textController.text.length);
      _speak(null, true);
    }
  }

  void _updateLanguage(String? language) {
    if (language == null) return;
    setState(() => _selectedLanguage = language);
    _safePlatformCall(() => _flutterTts.setLanguage(language));
  }

  @override
  void dispose() {
    _fallbackProgressTimer?.cancel();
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
            tooltip: widget.isDarkMode
                ? 'Switch to Light Mode'
                : 'Switch to Dark Mode',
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
    final hasValidHighlight = (_ttsState == TtsPlaybackState.playing ||
            _ttsState == TtsPlaybackState.paused) &&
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
            onChanged: (_) {
              _pausedCharOffset = 0;
              setState(() {});
            },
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
              key: const Key('tts_highlight_box'),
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
                onPressed: () => _speak(
                  null,
                  _ttsState == TtsPlaybackState.paused,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentBlue,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(CupertinoIcons.play_fill, size: 16),
                label: Text(
                  _ttsState == TtsPlaybackState.paused ? 'Resume' : 'Speak',
                ),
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
            divisions: 18,
            color: palette.accentBlue,
            onChanged: _updateSpeechRate,
            onChangeEnd: _applySettingWhilePlaying,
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
            onChangeEnd: _applySettingWhilePlaying,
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
            onChangeEnd: _applySettingWhilePlaying,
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
    ValueChanged<double>? onChangeEnd,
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
          onChangeEnd: onChangeEnd,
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
