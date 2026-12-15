import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_task_1_pingwenchao_226969/main.dart';
import 'package:lab_task_1_pingwenchao_226969/models/cloud_record.dart';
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
}
