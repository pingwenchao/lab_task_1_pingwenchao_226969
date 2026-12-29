/// Data model representing a single multiple-choice quiz question.
class QuizQuestion {
  final String topic;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const QuizQuestion({
    required this.topic,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

/// SSW3401 course knowledge bank covering Flutter state, hardware sensors,
/// local storage, cloud media, Firebase Auth, Firestore CRUD, layout, and async.
const List<QuizQuestion> ssw3401QuizQuestions = [
  QuizQuestion(
    topic: 'Flutter State',
    question:
        'Which method notifies the Flutter framework that internal state has changed and triggers a UI rebuild in a StatefulWidget?',
    options: [
      'initState()',
      'setState()',
      'dispose()',
      'createState()',
    ],
    correctIndex: 1,
    explanation:
        'Calling setState() marks the State object as dirty so Flutter schedules build() again with the updated variables.',
  ),
  QuizQuestion(
    topic: 'Week 6: Hardware',
    question:
        'Why should CameraController.dispose() be called inside the State.dispose() lifecycle method?',
    options: [
      'To automatically upload the photo to the cloud',
      'To switch from the rear camera to the front camera',
      'To release hardware camera resources and prevent memory leaks',
      'To convert JPEG bytes into PNG format',
    ],
    correctIndex: 2,
    explanation:
        'Releasing native camera controllers in dispose() prevents resource leaks and camera lockups when leaving the screen.',
  ),
  QuizQuestion(
    topic: 'Week 7: Local Storage',
    question:
        'How can a list of custom Dart model objects be stored inside SharedPreferences?',
    options: [
      'Serialize the list to a JSON string using jsonEncode()',
      'Pass the raw List<Object> directly to prefs.setList()',
      'Store each field in FirebaseAuth',
      'Save it as a StreamBuilder widget',
    ],
    correctIndex: 0,
    explanation:
        'SharedPreferences only stores primitives (String, int, double, bool, List<String>), so structured models are encoded via jsonEncode().',
  ),
  QuizQuestion(
    topic: 'Week 8: Cloud Media',
    question:
        'What is the maximum size of a single Cloud Firestore document when storing compressed Base64 media?',
    options: [
      '256 KB',
      '1 MiB (1,048,576 bytes)',
      '10 MB',
      'Unlimited on the Spark Plan',
    ],
    correctIndex: 1,
    explanation:
        'Firestore enforces a strict 1 MiB limit per document, so images stored as Base64 must be resized/compressed beforehand.',
  ),
  QuizQuestion(
    topic: 'Week 9: Firebase Auth',
    question:
        'Which FirebaseAuth stream emits updates automatically whenever a user signs in or signs out?',
    options: [
      'FirebaseAuth.instance.snapshots()',
      'FirebaseAuth.instance.authStateChanges()',
      'FirebaseAuth.instance.onCreateUser()',
      'FirebaseFirestore.instance.userStream()',
    ],
    correctIndex: 1,
    explanation:
        'authStateChanges() returns a Stream<User?> that works directly with StreamBuilder to switch between login and dashboard UIs.',
  ),
  QuizQuestion(
    topic: 'Week 9: Firestore CRUD',
    question:
        'Which Firestore method modifies specific fields of an existing document without overwriting the entire document?',
    options: [
      'collection.add({...})',
      'collection.doc(id).update({...})',
      'collection.doc(id).delete()',
      'collection.snapshots()',
    ],
    correctIndex: 1,
    explanation:
        'doc(id).update({...}) updates only the provided fields, whereas add() creates a new document with an auto-generated ID.',
  ),
  QuizQuestion(
    topic: 'UI & Layout',
    question:
        'Which widget helps prevent horizontal text overflow inside a Row on narrow mobile screens?',
    options: [
      'SizedBox(width: 1000)',
      'Expanded or Flexible',
      'SingleChildScrollView without constraints',
      'CircularProgressIndicator',
    ],
    correctIndex: 1,
    explanation:
        'Wrapping child widgets in Expanded or Flexible constrains their width to the remaining space inside a Row.',
  ),
  QuizQuestion(
    topic: 'Async Flutter',
    question:
        'Why do we check `if (!mounted) return;` after an `await` call before using `context` or `setState`?',
    options: [
      'To force Flutter to restart the app',
      'To verify the widget is still in the widget tree before updating UI',
      'To encrypt SharedPreferences keys',
      'To bypass Firebase security rules',
    ],
    correctIndex: 1,
    explanation:
        'If the user navigated away while an async Future was running, calling setState() or accessing context on an unmounted widget throws errors.',
  ),
];
