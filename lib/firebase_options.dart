import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Config for Firebase project dash-flow-8a6dd, the same project the API uses to send pushes.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Push is only set up for Android and iOS.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Push is not configured for $defaultTargetPlatform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDzvhOvYjQRLtHaUxJovmzt7daPN-Eo89U',
    appId: '1:1077355823086:android:a1867e854fef2e76f958ff',
    messagingSenderId: '1077355823086',
    projectId: 'dash-flow-8a6dd',
    storageBucket: 'dash-flow-8a6dd.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDNdoU5c3S1Hn_2az8fatvsaHPrFbykwAo',
    appId: '1:1077355823086:ios:ef35918ad91dc391f958ff',
    messagingSenderId: '1077355823086',
    projectId: 'dash-flow-8a6dd',
    storageBucket: 'dash-flow-8a6dd.firebasestorage.app',
    iosBundleId: 'com.difmo.dashflow',
  );
}
