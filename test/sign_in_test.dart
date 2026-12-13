import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_runner/backend.dart';
import 'package:food_runner/firebase_options.dart';
import 'package:food_runner/main.dart';

void main() {
  test('Android Firebase options target the configured Firebase project', () {
    expect(DefaultFirebaseOptions.android.projectId, 'project2-d5b5f');
    expect(
      DefaultFirebaseOptions.android.appId,
      '1:983298088664:android:997ba7e4e3b469f6fb81ad',
    );
  });

  test('Firebase failures log operation, code, message, and stack', () {
    final logs = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
    addTearDown(() => debugPrint = originalDebugPrint);

    final error = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
      message: 'Firestore rules rejected the request',
    );
    expect(
      message(error),
      contains('Verify your account role and Firestore rules'),
    );
    reportError(
      'read Firestore order',
      error,
      StackTrace.fromString('test stack trace'),
    );
    expect(
      logs.join('\n'),
      allOf(
        contains(
          'read Firestore order failed: FirebaseException code=permission-denied plugin=cloud_firestore: Firestore rules rejected the request',
        ),
        contains('test stack trace'),
      ),
    );
  });

  testWidgets('Invalid credentials stay on form before any backend call', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignIn()));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.textContaining('Enter a valid email'), findsOneWidget);
    
  });
  testWidgets('Reset mode only asks for email', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignIn()));
    await tester.tap(find.text('Forgot password?'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Request reset'), findsOneWidget);
  });
}
