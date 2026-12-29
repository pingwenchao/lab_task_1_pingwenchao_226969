import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quiz_question.dart';
import '../theme/apple_palette.dart';
import 'tts_page.dart';

/// Lab Task 3: Apple HIG Interactive Knowledge Quiz with integrated TTS readout.
///
/// Demonstrates:
/// 1. Stateful quiz progression (`_currentIndex`, `_selectedOptionIndex`, lock state)
/// 2. Bounds-safe navigation and completion summary with percentage grading
/// 3. Persisted best score via `SharedPreferences`
/// 4. Clean one-tap reset / retake with zero residual state
/// 5. Question narration via `flutter_tts` and clean disposal in `dispose()`
class QuizPage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final List<QuizQuestion> questions;

  const QuizPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.questions = ssw3401QuizQuestions,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const String _bestScoreKey = 'lab3_quiz_best_score';

  final FlutterTts _flutterTts = FlutterTts();

  int _currentIndex = 0;
  int _score = 0;
  int _bestScore = 0;
  int? _selectedOptionIndex;
  bool _hasSubmittedAnswer = false;
  bool _isQuizCompleted = false;
  bool _isReadingQuestion = false;
  late List<int?> _userAnswers;

  List<QuizQuestion> get _questions => widget.questions;

  @override
  void initState() {
    super.initState();
    _userAnswers = List<int?>.filled(_questions.length, null);
    _initTts();
    _loadBestScore();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.setLanguage('en-US');
      await _flutterTts.setSpeechRate(0.5);
      _flutterTts.setCompletionHandler(() {
        if (mounted) setState(() => _isReadingQuestion = false);
      });
      _flutterTts.setCancelHandler(() {
        if (mounted) setState(() => _isReadingQuestion = false);
      });
      _flutterTts.setErrorHandler((_) {
        if (mounted) setState(() => _isReadingQuestion = false);
      });
    } catch (_) {
      // Safe fallback when running on headless tests / devices without TTS.
    }
  }

  @override
  void dispose() {
    _flutterTts.stop();
    super.dispose();
  }

  Future<void> _stopSpeech() async {
    try {
      await _flutterTts.stop();
    } catch (_) {}
    if (mounted && _isReadingQuestion) {
      setState(() => _isReadingQuestion = false);
    }
  }

  String _buildQuestionSpeech(QuizQuestion q, int index) {
    final buffer = StringBuffer('Question ${index + 1}. ${q.question} ');
    for (int i = 0; i < q.options.length; i++) {
      buffer.write('Option ${String.fromCharCode(65 + i)}: ${q.options[i]}. ');
    }
    return buffer.toString();
  }

  Future<void> _toggleReadCurrentQuestion(QuizQuestion q) async {
    HapticFeedback.selectionClick();
    if (_isReadingQuestion) {
      await _stopSpeech();
      return;
    }
    setState(() => _isReadingQuestion = true);
    try {
      await _flutterTts.speak(_buildQuestionSpeech(q, _currentIndex));
    } catch (_) {
      if (mounted) setState(() => _isReadingQuestion = false);
    }
  }

  Future<void> _openTtsStudio() async {
    unawaited(_stopSpeech());
    if (!mounted) return;
    final currentText = (!_isQuizCompleted && _questions.isNotEmpty)
        ? _buildQuestionSpeech(_questions[_currentIndex], _currentIndex)
        : null;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TtsPage(
          isDarkMode: widget.isDarkMode,
          onToggleTheme: widget.onToggleTheme,
          initialText: currentText,
          showBackButton: true,
        ),
      ),
    );
  }

  Future<void> _loadBestScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBest = prefs.getInt(_bestScoreKey) ?? 0;
      if (mounted) setState(() => _bestScore = savedBest);
    } catch (_) {}
  }

  Future<void> _saveBestScoreIfHigher(int score) async {
    if (score <= _bestScore) return;
    setState(() => _bestScore = score);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_bestScoreKey, score);
    } catch (_) {}
  }

  void _selectOption(int index) {
    if (_hasSubmittedAnswer) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedOptionIndex = index);
  }

  void _submitCurrentAnswer() {
    if (_selectedOptionIndex == null ||
        _hasSubmittedAnswer ||
        _currentIndex >= _questions.length) {
      return;
    }
    HapticFeedback.mediumImpact();
    final currentQuestion = _questions[_currentIndex];
    final isCorrect = _selectedOptionIndex == currentQuestion.correctIndex;

    setState(() {
      _hasSubmittedAnswer = true;
      _userAnswers[_currentIndex] = _selectedOptionIndex;
      if (isCorrect) _score++;
    });
  }

  Future<void> _nextQuestionOrFinish() async {
    unawaited(_stopSpeech());
    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOptionIndex = null;
        _hasSubmittedAnswer = false;
      });
    } else {
      await _saveBestScoreIfHigher(_score);
      if (mounted) {
        setState(() => _isQuizCompleted = true);
      }
    }
  }

  void _resetQuiz() {
    unawaited(_stopSpeech());
    HapticFeedback.lightImpact();
    setState(() {
      _currentIndex = 0;
      _score = 0;
      _selectedOptionIndex = null;
      _hasSubmittedAnswer = false;
      _isQuizCompleted = false;
      _userAnswers = List<int?>.filled(_questions.length, null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      appBar: AppBar(
        backgroundColor: palette.groupedBackground,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Interactive Quiz',
          style: TextStyle(
            color: palette.primaryText,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Open TTS Studio',
            icon: Icon(
              CupertinoIcons.speaker_2_fill,
              color: palette.accentBlue,
            ),
            onPressed: _openTtsStudio,
          ),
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
          IconButton(
            tooltip: 'Restart Quiz',
            icon: Icon(
              CupertinoIcons.restart,
              color: palette.secondaryText,
            ),
            onPressed: _resetQuiz,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _questions.isEmpty
          ? Center(
              child: Text(
                'No quiz questions available.',
                style: TextStyle(color: palette.secondaryText),
              ),
            )
          : (_isQuizCompleted
              ? _buildSummaryView(palette)
              : _buildQuizView(palette)),
    );
  }

  Widget _buildQuizView(ApplePalette palette) {
    final question = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return SafeArea(
      top: false,
      child: Column(
        children: [
          _buildProgressHeader(palette, question.topic, progress),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.separator, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Question ${_currentIndex + 1}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accentBlue,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: _isReadingQuestion
                                    ? palette.systemRed.withValues(alpha: 0.14)
                                    : palette.accentBlue.withValues(alpha: 0.12),
                                foregroundColor: _isReadingQuestion
                                    ? palette.systemRed
                                    : palette.accentBlue,
                              ),
                              onPressed: () =>
                                  _toggleReadCurrentQuestion(question),
                              icon: Icon(
                                _isReadingQuestion
                                    ? CupertinoIcons.stop_fill
                                    : CupertinoIcons.speaker_2_fill,
                                size: 15,
                              ),
                              label: Text(
                                _isReadingQuestion ? 'Stop' : 'Read Aloud',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          question.question,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.38,
                            color: palette.primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...List.generate(question.options.length, (index) {
                    return _buildOptionTile(
                      palette: palette,
                      index: index,
                      text: question.options[index],
                      correctIndex: question.correctIndex,
                    );
                  }),
                  if (_hasSubmittedAnswer) ...[
                    const SizedBox(height: 8),
                    _buildFeedbackBox(palette, question),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomActionBar(palette, isLastQuestion),
        ],
      ),
    );
  }

  Widget _buildProgressHeader(
    ApplePalette palette,
    String topic,
    double progress,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        border: Border(bottom: BorderSide(color: palette.separator, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Question ${_currentIndex + 1} of ${_questions.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: palette.primaryText,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.secondarySurface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      topic,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.secondaryText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentBlue,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Score: $_score',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: palette.secondarySurface,
              color: palette.accentBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionTile({
    required ApplePalette palette,
    required int index,
    required String text,
    required int correctIndex,
  }) {
    final bool isSelected = _selectedOptionIndex == index;
    final bool isCorrectOption = index == correctIndex;

    Color borderColor = palette.separator;
    Color fillColor = palette.cardSurface;
    Color badgeColor = palette.secondarySurface;
    Color badgeTextColor = palette.primaryText;
    IconData? trailingIcon;
    Color? trailingColor;

    if (!_hasSubmittedAnswer) {
      if (isSelected) {
        borderColor = palette.accentBlue;
        fillColor = palette.accentBlue.withValues(alpha: 0.08);
        badgeColor = palette.accentBlue;
        badgeTextColor = Colors.white;
      }
    } else {
      if (isCorrectOption) {
        borderColor = palette.systemGreen;
        fillColor = palette.systemGreen.withValues(alpha: 0.10);
        badgeColor = palette.systemGreen;
        badgeTextColor = Colors.white;
        trailingIcon = CupertinoIcons.check_mark_circled_solid;
        trailingColor = palette.systemGreen;
      } else if (isSelected) {
        borderColor = palette.systemRed;
        fillColor = palette.systemRed.withValues(alpha: 0.10);
        badgeColor = palette.systemRed;
        badgeTextColor = Colors.white;
        trailingIcon = CupertinoIcons.clear_circled_solid;
        trailingColor = palette.systemRed;
      }
    }

    final letter = String.fromCharCode(65 + index);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: _hasSubmittedAnswer ? null : () => _selectOption(index),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: isSelected || (_hasSubmittedAnswer && isCorrectOption)
                  ? 1.8
                  : 0.6,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: badgeColor,
                child: Text(
                  letter,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: badgeTextColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: palette.primaryText,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, color: trailingColor, size: 22),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackBox(ApplePalette palette, QuizQuestion question) {
    final isCorrect = _selectedOptionIndex == question.correctIndex;
    final tint = isCorrect ? palette.systemGreen : palette.systemOrange;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isCorrect
                ? CupertinoIcons.lightbulb_fill
                : CupertinoIcons.info_circle_fill,
            color: tint,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? 'Correct!' : 'Incorrect Answer',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tint,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  question.explanation,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: palette.primaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(ApplePalette palette, bool isLastQuestion) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        border: Border(top: BorderSide(color: palette.separator, width: 0.5)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: _hasSubmittedAnswer
            ? FilledButton.icon(
                onPressed: _nextQuestionOrFinish,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentBlue,
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  isLastQuestion
                      ? CupertinoIcons.chart_bar_fill
                      : CupertinoIcons.arrow_right,
                  size: 18,
                ),
                label: Text(
                  isLastQuestion ? 'View Score Summary' : 'Next Question',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              )
            : FilledButton.icon(
                onPressed:
                    _selectedOptionIndex == null ? null : _submitCurrentAnswer,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.systemGreen,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(CupertinoIcons.checkmark_alt, size: 19),
                label: const Text(
                  'Check Answer',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
      ),
    );
  }

  Widget _buildSummaryView(ApplePalette palette) {
    final total = _questions.length;
    final percentage = ((_score / total) * 100).round();

    String gradeLabel;
    Color gradeColor;
    IconData gradeIcon;

    if (percentage >= 80) {
      gradeLabel = 'Excellent Mastery!';
      gradeColor = palette.systemGreen;
      gradeIcon = CupertinoIcons.rosette;
    } else if (percentage >= 50) {
      gradeLabel = 'Good Effort!';
      gradeColor = palette.systemOrange;
      gradeIcon = CupertinoIcons.hand_thumbsup_fill;
    } else {
      gradeLabel = 'Keep Practicing!';
      gradeColor = palette.systemRed;
      gradeIcon = CupertinoIcons.book_fill;
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.separator, width: 0.5),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: gradeColor.withValues(alpha: 0.14),
                    child: Icon(gradeIcon, size: 36, color: gradeColor),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    gradeLabel,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: gradeColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$_score / $total Correct ($percentage%)',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: palette.primaryText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      Chip(
                        backgroundColor: palette.secondarySurface,
                        side: BorderSide.none,
                        avatar: Icon(
                          CupertinoIcons.star_fill,
                          size: 16,
                          color: palette.systemOrange,
                        ),
                        label: Text(
                          'Best Score: $_bestScore / $total',
                          style: TextStyle(color: palette.primaryText),
                        ),
                      ),
                      Chip(
                        backgroundColor: palette.secondarySurface,
                        side: BorderSide.none,
                        avatar: Icon(
                          CupertinoIcons.xmark_circle_fill,
                          size: 16,
                          color: palette.systemRed,
                        ),
                        label: Text(
                          'Incorrect: ${total - _score}',
                          style: TextStyle(color: palette.primaryText),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: _resetQuiz,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accentBlue,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(CupertinoIcons.restart, size: 18),
                      label: const Text(
                        'Retake Quiz',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Answer Review',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.primaryText,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(_questions.length, (index) {
              final q = _questions[index];
              final selected = _userAnswers[index];
              final isCorrect = selected == q.correctIndex;
              final tint = isCorrect ? palette.systemGreen : palette.systemRed;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: tint.withValues(alpha: 0.45),
                    width: 0.8,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isCorrect
                              ? CupertinoIcons.check_mark_circled_solid
                              : CupertinoIcons.clear_circled_solid,
                          color: tint,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Q${index + 1}. ${q.question}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: palette.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your Answer: ${selected != null ? q.options[selected] : "None"}',
                      style: TextStyle(
                        fontSize: 13,
                        color: tint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!isCorrect)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Correct Answer: ${q.options[q.correctIndex]}',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.systemGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      q.explanation,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
