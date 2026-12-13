import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';

typedef Data = Map<String, dynamic>;
const local = bool.fromEnvironment('EMULATORS', defaultValue: false);
const external = bool.fromEnvironment('EXTERNAL_SCORING');
const demoId = 'demo-food-runner';
const emulatorProjectId = String.fromEnvironment(
  'FIREBASE_PROJECT_ID',
  defaultValue: demoId,
);
FirebaseFirestore get db => FirebaseFirestore.instance;
FirebaseAuth get auth => FirebaseAuth.instance;
late SharedPreferences prefs;
int stale = 60, lost = 300;
bool recommendationEnabled = true;
String? tappedOrder;
bool tappedOffer = false;
void Function(String, {required bool isOffer})? openNotification;
Future<void> initBackend() async {
  prefs = await SharedPreferences.getInstance();
  final host = const String.fromEnvironment('EMULATOR_HOST').isEmpty
      ? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? '10.0.2.2'
            : 'localhost')
      : const String.fromEnvironment('EMULATOR_HOST');
  if (local && kIsWeb) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:1234567890:android:0123456789abcdef',
        messagingSenderId: '1234567890',
        projectId: emulatorProjectId,
        storageBucket: '$emulatorProjectId.appspot.com',
        authDomain: '$emulatorProjectId.firebaseapp.com',
      ),
    );
  } else {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (local) {
    await auth.useAuthEmulator(host, 9099);
    db.useFirestoreEmulator(host, 8080);
    FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
    await FirebaseStorage.instance.useStorageEmulator(host, 9199);
  } else {
    if (!kIsWeb) {
      FlutterError.onError = (details) {
        reportError('uncaught Flutter error', details.exception, details.stack);
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        reportError('uncaught platform error', error, stack);
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
    final rc = FirebaseRemoteConfig.instance;
    await rc.setDefaults({
      'location_stale_seconds': 60,
      'location_lost_seconds': 300,
      'assignment_recommendation_enabled': true,
    });
    try {
      await rc.fetchAndActivate().timeout(const Duration(seconds: 5));
    } catch (e, stackTrace) {
      reportError('fetch remote configuration (using defaults)', e, stackTrace);
    }
    stale = rc.getInt('location_stale_seconds').clamp(10, 240);
    lost = rc.getInt('location_lost_seconds').clamp(stale + 1, 600);
    recommendationEnabled = rc.getBool('assignment_recommendation_enabled');
    void tap(RemoteMessage m) {
      final id = m.data['orderId'];
      if (id is String && RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(id)) {
        tappedOrder = id;
        tappedOffer = m.data['notificationType'] == 'ready_offer';
        openNotification?.call(id, isOffer: tappedOffer);
      }
    }

    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) tap(first);
    FirebaseMessaging.onMessageOpenedApp.listen(tap);
  }
  // Use an in-memory Firestore cache on shared demo devices.
  db.settings = Settings(
    persistenceEnabled: false,
    host: local ? '$host:8080' : null,
    sslEnabled: !local,
  );
}

Future<Data> command(String name, Data data) async {
  final result = await FirebaseFunctions.instance
      .httpsCallable(
        name,
        options: HttpsCallableOptions(timeout: const Duration(seconds: 18)),
      )
      .call(data);
  return Map<String, dynamic>.from(result.data as Map);
}

Future<void> logAction(String name) async {
  if (!local) {
    try {
      await FirebaseAnalytics.instance.logEvent(name: name);
    } catch (e, stackTrace) {
      reportError('log analytics event "$name"', e, stackTrace);
    }
  }
}

String money(num cents) => '\$' + (cents / 100).toStringAsFixed(2);
String message(Object e) {
  if (e is FirebaseAuthException)
    return switch (e.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Check your email and password.',
      'invalid-email' => 'Enter a valid email address.',
      'email-already-in-use' => 'An account already uses this email address.',
      'weak-password' => 'Choose a stronger password (at least 8 characters).',
      'too-many-requests' => 'Too many attempts. Wait a few minutes and retry.',
      'network-request-failed' =>
        'Could not reach Firebase. Check your internet connection and retry.',
      'operation-not-allowed' =>
        'Email/password sign-in is disabled in Firebase Authentication.',
      _ => e.message ?? e.code,
    };
  if (e is FirebaseFunctionsException)
    return switch (e.code) {
      'permission-denied' =>
        'This action is not permitted for your account. Verify your role and deployed Functions.',
      'unauthenticated' => 'Your session expired. Sign in again and retry.',
      'unavailable' =>
        'Firebase is temporarily unreachable. Check your connection and retry.',
      _ => e.message ?? e.code,
    };
  if (e is FirebaseException)
    return switch (e.code) {
      'permission-denied' =>
        'Your account cannot access this data. Verify your account role and Firestore rules.',
      'unauthenticated' => 'Your session expired. Sign in again and retry.',
      'unavailable' =>
        'Firebase is temporarily unreachable. Check your connection and retry.',
      _ => e.message ?? e.code,
    };
  return e.toString().replaceFirst('Exception: ', '');
}

void reportError(String operation, Object error, [StackTrace? stackTrace]) {
  if (!kDebugMode) return;
  final code = error is FirebaseException ? ' code=${error.code}' : '';
  final plugin = error is FirebaseException ? ' plugin=${error.plugin}' : '';
  final details = error is FirebaseException ? error.message : null;
  debugPrint(
    '$operation failed: ${error.runtimeType}$code$plugin'
    '${details == null ? ': $error' : ': $details'}',
  );
  debugPrint((stackTrace ?? StackTrace.current).toString());
}
