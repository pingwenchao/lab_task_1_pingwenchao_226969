import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_task_1_pingwenchao_226969/main.dart';
import 'package:lab_task_1_pingwenchao_226969/models/cloud_record.dart';
import 'package:lab_task_1_pingwenchao_226969/models/quiz_question.dart';
import 'package:lab_task_1_pingwenchao_226969/pages/quiz_page.dart';
import 'package:lab_task_1_pingwenchao_226969/pages/tts_page.dart';
import 'package:lab_task_1_pingwenchao_226969/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('AuthPage renders Sign In / Register modes and validates input', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MyApp(firebaseReady: false));
    await tester.pumpAndSettle();

    expect(find.text('GeoPhoto Cloud'), findsOneWidget);
    expect(find.text('Sign In'), findsNWidgets(2));
    expect(find.text('Register'), findsOneWidget);

    // Trigger form validation on empty Sign In submission
    final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In');
    await tester.ensureVisible(signInBtn);
    await tester.pumpAndSettle();
    await tester.tap(signInBtn);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    // Switch to Register mode and verify Full Name field appears
    final registerTab = find.text('Register');
    await tester.ensureVisible(registerTab);
    await tester.pumpAndSettle();
    await tester.tap(registerTab);
    await tester.pumpAndSettle();
    expect(find.text('FULL NAME'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('GeoPhoto renders Apple HIG UI and persists theme toggle', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MyApp(
        homeBuilderOverride: (isDarkMode, onToggleTheme) => GeoPhotoHomePage(
          isDarkMode: isDarkMode,
          onToggleTheme: onToggleTheme,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GeoPhoto'), findsOneWidget);
    expect(find.text('No Photo Captured Yet'), findsOneWidget);
    expect(find.text('GPS Telemetry'), findsOneWidget);
    expect(find.text('Capture & Tag GPS'), findsOneWidget);

    // Toggle Dark Mode and verify icon updates
    expect(find.byIcon(CupertinoIcons.moon_fill), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.moon_fill));
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.sun_max_fill), findsOneWidget);

    // Scroll down to reveal Storage & Cache Inspector
    await tester.scrollUntilVisible(
      find.text('Storage & Cache Inspector'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
    await tester.pumpAndSettle();

    expect(find.text('Storage & Cache Inspector'), findsOneWidget);
    await tester.tap(find.text('Storage & Cache Inspector'));
    await tester.pumpAndSettle();
    expect(find.text('SharedPreferences (JSON)'), findsOneWidget);
  });

  test('AuthService translates FirebaseAuthException codes clearly', () {
    expect(
      AuthService.friendlyAuthError(
        FirebaseAuthException(code: 'invalid-credential'),
      ),
      contains('Invalid email or password'),
    );
    expect(
      AuthService.friendlyAuthError(
        FirebaseAuthException(code: 'email-already-in-use'),
      ),
      contains('already registered'),
    );
    expect(
      AuthService.friendlyAuthError(
        FirebaseAuthException(code: 'network-request-failed'),
      ),
      contains('Network error'),
    );
  });

  test('CloudGeoRecord produces valid Firestore create and update maps', () {
    const record = CloudGeoRecord(
      id: 'doc_123',
      uid: 'uid_abc',
      authorEmail: '226969@student.upm.edu.my',
      authorName: 'Ping Wenchao',
      title: 'UPM Library Visit',
      category: 'Campus',
      note: 'Testing Firestore CRUD',
      locationLabel: 'Serdang',
      latitude: 2.9991,
      longitude: 101.7079,
    );

    final createMap = record.toCreateMap();
    expect(createMap['uid'], 'uid_abc');
    expect(createMap['title'], 'UPM Library Visit');
    expect(createMap['category'], 'Campus');
    expect(createMap.containsKey('createdAt'), isTrue);
    expect(createMap.containsKey('updatedAt'), isTrue);

    final updateMap = record.toUpdateMap();
    expect(updateMap.containsKey('uid'), isFalse);
    expect(updateMap['title'], 'UPM Library Visit');
    expect(updateMap.containsKey('updatedAt'), isTrue);
  });

  testWidgets('QuizPage progresses, scores accurately, and resets cleanly', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    expect(ssw3401QuizQuestions.length, 8);

    const sampleQuestions = [
      QuizQuestion(
        topic: 'State',
        question: 'Which method triggers a StatefulWidget rebuild?',
        options: ['initState()', 'setState()', 'dispose()', 'main()'],
        correctIndex: 1,
        explanation: 'setState() schedules a rebuild.',
      ),
      QuizQuestion(
        topic: 'Lifecycle',
        question: 'Where should TTS resources be stopped and released?',
        options: ['build()', 'dispose()', 'main()', 'theme()'],
        correctIndex: 1,
        explanation: 'Always release controllers inside dispose().',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(
          isDarkMode: false,
          onToggleTheme: () {},
          questions: sampleQuestions,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('Score: 0'), findsOneWidget);

    // Answer Question 1 correctly (setState()).
    await tester.tap(find.text('setState()'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check Answer'));
    await tester.pumpAndSettle();
    expect(find.text('Correct!'), findsOneWidget);
    expect(find.text('Score: 1'), findsOneWidget);

    await tester.tap(find.text('Next Question'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 2'), findsOneWidget);

    // Answer Question 2 incorrectly (build()).
    await tester.tap(find.text('build()'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check Answer'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect Answer'), findsOneWidget);

    await tester.tap(find.text('View Score Summary'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2 Correct (50%)'), findsOneWidget);
    expect(find.text('Good Effort!'), findsOneWidget);

    // Retake resets all state cleanly with zero residual values.
    await tester.tap(find.text('Retake Quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('Score: 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TtsPage shows word highlight, supports Pause/Resume, speed slider & disposes cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TtsPage(
                        isDarkMode: false,
                        onToggleTheme: () {},
                        showBackButton: true,
                      ),
                    ),
                  );
                },
                child: const Text('Open TTS'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open TTS'));
    await tester.pumpAndSettle();

    expect(find.text('Text-to-Speech'), findsOneWidget);
    expect(find.text('READY'), findsOneWidget);
    expect(find.text('Speak'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('0.50x'), findsOneWidget);

    // Speak activates SPEAKING and shows yellow highlighted word box immediately.
    await tester.tap(find.text('Speak'));
    await tester.pump();
    expect(find.text('SPEAKING'), findsOneWidget);
    expect(find.byKey(const Key('tts_highlight_box')), findsOneWidget);
    expect(find.textContaining('Word: "Welcome"'), findsOneWidget);

    // Advance timer so highlight progresses past the first word.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Word: "to"'), findsOneWidget);

    // Pause preserves highlight box and switches primary button to Resume.
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.byKey(const Key('tts_highlight_box')), findsOneWidget);

    // Resume continues speaking from paused word instead of resetting to Welcome.
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('SPEAKING'), findsOneWidget);
    expect(find.textContaining('Word: "to"'), findsOneWidget);

    // Update speech rate slider down to 0.10x and up to 0.90x.
    final sliderFinder = find.byKey(const Key('tts_speech_rate_slider'));
    await tester.ensureVisible(sliderFinder);
    final Slider rateSlider = tester.widget(sliderFinder);
    rateSlider.onChanged?.call(0.1);
    await tester.pump();
    expect(find.text('0.10x'), findsOneWidget);
    rateSlider.onChanged?.call(0.9);
    await tester.pump();
    expect(find.text('0.90x'), findsOneWidget);

    // Stop clears highlight and returns to READY.
    final stopFinder = find.text('Stop');
    await tester.ensureVisible(stopFinder);
    await tester.tap(stopFinder);
    await tester.pump();
    expect(find.text('READY'), findsOneWidget);
    expect(find.byKey(const Key('tts_highlight_box')), findsNothing);

    // Tap preset chip to load its text into the controller.
    final presetFinder = find.text('Bahasa Melayu');
    await tester.ensureVisible(presetFinder);
    await tester.tap(presetFinder);
    await tester.pump();
    expect(
      find.textContaining('Selamat datang ke makmal SSW3401'),
      findsOneWidget,
    );

    // Pop route to verify dispose() cancels timers & stops TTS cleanly.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Open TTS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
