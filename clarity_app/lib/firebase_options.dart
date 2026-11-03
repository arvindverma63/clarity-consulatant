import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC7SJXT92-2JCE_l7rESoXXFufV_zBnqnA',
    appId: '1:423755670572:web:e0ff00f68d6825e2109d89',
    messagingSenderId: '423755670572',
    projectId: 'clarity-7ee08',
    storageBucket: 'clarity-7ee08.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC7SJXT92-2JCE_l7rESoXXFufV_zBnqnA',
    appId: '1:423755670572:android:e0ff00f68d6825e2109d89',
    messagingSenderId: '423755670572',
    projectId: 'clarity-7ee08',
    storageBucket: 'clarity-7ee08.firebasestorage.app',
  );
}
