import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/app_exception.dart';
import '../firebase_options.dart';

// 진행 중인 요청만 공유한다. 실패한 요청은 보관하지 않아 재시도가 가능하다.
Future<FirebaseApp>? _initialization;

/// 생성된 실제 플랫폼 옵션으로 기본 앱을 초기화하거나 기존 기본 앱을 재사용한다.
Future<void> initializeFirebase() async {
  final options = DefaultFirebaseOptions.currentPlatform;

  for (final app in Firebase.apps) {
    if (app.name == '[DEFAULT]') {
      _verifyConfiguration(app, options);
      return;
    }
  }

  // 재시도 버튼 등에서 동시에 호출하더라도 SDK 초기화 요청은 하나만 만든다.
  final request = _initialization ??= Firebase.initializeApp(options: options);
  try {
    _verifyConfiguration(await request, options);
  } finally {
    if (identical(_initialization, request)) _initialization = null;
  }
}

void _verifyConfiguration(FirebaseApp app, FirebaseOptions options) {
  if (app.options.projectId != options.projectId ||
      app.options.appId != options.appId) {
    throw const AppException(
      AppErrorCode.configuration,
      'Firebase 앱 설정이 일치하지 않아요.',
    );
  }
  debugPrint(
    '[FindIt] Firebase ready: project=${app.options.projectId}, app=${app.name}',
  );
}
