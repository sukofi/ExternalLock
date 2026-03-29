import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB-dwvA38ZjAXtJRyaw6o78K4Wip8rEbY8',
    appId: '1:833501727311:web:14a9b049b7e0acb6c2f83a',
    messagingSenderId: '833501727311',
    projectId: 'external-lock-sukofi',
    authDomain: 'external-lock-sukofi.firebaseapp.com',
    storageBucket: 'external-lock-sukofi.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB-dwvA38ZjAXtJRyaw6o78K4Wip8rEbY8',
    appId: '1:833501727311:android:f10cde0913602ceec2f83a',
    messagingSenderId: '833501727311',
    projectId: 'external-lock-sukofi',
    storageBucket: 'external-lock-sukofi.firebasestorage.app',
  );

  // iOS は後で flutterfire configure --platforms=ios で追加
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB-dwvA38ZjAXtJRyaw6o78K4Wip8rEbY8',
    appId: '1:833501727311:web:14a9b049b7e0acb6c2f83a',
    messagingSenderId: '833501727311',
    projectId: 'external-lock-sukofi',
    storageBucket: 'external-lock-sukofi.firebasestorage.app',
    iosBundleId: 'com.externallock.externalLock',
  );
}
