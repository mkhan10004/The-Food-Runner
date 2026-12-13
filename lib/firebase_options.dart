import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Cloud Firebase configuration is provided for Android only. '
        'Use the local emulator configuration for web.',
      );
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase options are not configured for this platform.',
        );
    }
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyAlcIbarut_vPlBxGfZZN4qzyj1HMPdvOw',
    appId: '1:983298088664:android:997ba7e4e3b469f6fb81ad',
    messagingSenderId: '983298088664',
    projectId: 'project2-d5b5f',
    storageBucket: 'project2-d5b5f.firebasestorage.app',
  );
}
