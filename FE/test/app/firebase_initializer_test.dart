import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    as platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/firebase_initializer.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/firebase_options.dart';

/// SDK 호출 경계를 대체한다. 실제 Android 초기화 검증과는 별개다.
class _TestFirebasePlatform extends platform.FirebasePlatform {
  final List<platform.FirebaseAppPlatform> registered = [];
  int calls = 0;
  FirebaseOptions? receivedOptions;
  Completer<void>? barrier;
  bool failNext = false;

  @override
  List<platform.FirebaseAppPlatform> get apps => List.unmodifiable(registered);

  @override
  Future<platform.FirebaseAppPlatform> initializeApp({
    String? name,
    FirebaseOptions? options,
  }) async {
    calls++;
    receivedOptions = options;
    await barrier?.future;
    if (failNext) {
      failNext = false;
      throw StateError('test initialization failure');
    }
    final app = platform.FirebaseAppPlatform(name ?? '[DEFAULT]', options!);
    registered.add(app);
    return app;
  }
}

void main() {
  late _TestFirebasePlatform fake;
  platform.FirebasePlatform? previousDelegate;
  TargetPlatform? previousTarget;

  setUp(() {
    previousDelegate = Firebase.delegatePackingProperty;
    previousTarget = debugDefaultTargetPlatformOverride;
    fake = _TestFirebasePlatform();
    Firebase.delegatePackingProperty = fake;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() {
    Firebase.delegatePackingProperty = previousDelegate;
    debugDefaultTargetPlatformOverride = previousTarget;
  });

  test('Android 생성 옵션으로 초기화하고 반복 호출은 기존 앱을 재사용한다', () async {
    await initializeFirebase();
    await initializeFirebase();
    expect(fake.calls, 1);
    expect(fake.registered.length, 1);
    expect(fake.receivedOptions, DefaultFirebaseOptions.currentPlatform);
  });

  test('iOS도 해당 플랫폼의 등록된 Firebase 앱으로 초기화한다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await initializeFirebase();
    expect(fake.calls, 1);
    expect(fake.receivedOptions, DefaultFirebaseOptions.ios);
    expect(fake.receivedOptions!.appId, contains(':ios:'));
  });

  test('iOS 네이티브 설정·Dart 옵션·번들 ID가 일치하고 앱 리소스에 포함된다', () {
    final plist = File(
      'ios/Runner/GoogleService-Info.plist',
    ).readAsStringSync();
    String value(String key) => RegExp(
      '<key>$key</key>\\s*<string>([^<]+)</string>',
    ).firstMatch(plist)!.group(1)!;
    final options = DefaultFirebaseOptions.ios;
    expect(options.appId, value('GOOGLE_APP_ID'));
    expect(options.projectId, value('PROJECT_ID'));
    expect(options.messagingSenderId, value('GCM_SENDER_ID'));
    expect(options.apiKey, value('API_KEY'));
    expect(options.iosBundleId, value('BUNDLE_ID'));
    expect(options.projectId, DefaultFirebaseOptions.android.projectId);
    final xcode = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(
      xcode,
      contains('PRODUCT_BUNDLE_IDENTIFIER = ${options.iosBundleId};'),
    );
    expect(xcode, contains('GoogleService-Info.plist in Resources'));
  });

  test('동시 호출은 SDK 초기화 요청 하나를 공유한다', () async {
    final barrier = Completer<void>();
    fake.barrier = barrier;
    final first = initializeFirebase();
    final second = initializeFirebase();
    barrier.complete();
    await Future.wait([first, second]);
    expect(fake.calls, 1);
    expect(fake.registered.length, 1);
  });

  test('실패한 요청을 제거하여 다음 호출에서 다시 초기화한다', () async {
    fake.failNext = true;
    await expectLater(initializeFirebase(), throwsStateError);
    await initializeFirebase();
    expect(fake.calls, 2);
    expect(fake.registered.length, 1);
  });

  test('다른 프로젝트의 기존 기본 앱을 조용히 재사용하지 않는다', () async {
    fake.registered.add(
      platform.FirebaseAppPlatform(
        '[DEFAULT]',
        DefaultFirebaseOptions.android.copyWith(
          projectId: 'mismatched-project-in-unit-test',
        ),
      ),
    );
    await expectLater(
      initializeFirebase(),
      throwsA(
        isA<AppException>().having(
          (error) => error.code,
          'code',
          AppErrorCode.configuration,
        ),
      ),
    );
    expect(fake.calls, 0);
  });

  test('실제 Android 설정의 프로젝트·앱 ID·패키지가 일치한다', () {
    final config =
        jsonDecode(File('android/app/google-services.json').readAsStringSync())
            as Map<String, dynamic>;
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final package = RegExp(
      r'applicationId\s*=\s*"([^"]+)"',
    ).firstMatch(gradle)!.group(1);
    final client = (config['client'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere(
          (client) =>
              client['client_info']['android_client_info']['package_name'] ==
              package,
        );
    expect(package, 'com.example.findit');
    expect(config['project_info']['project_id'], 'findit-340bc');
    expect(
      DefaultFirebaseOptions.android.projectId,
      config['project_info']['project_id'],
    );
    expect(
      DefaultFirebaseOptions.android.appId,
      client['client_info']['mobilesdk_app_id'],
    );
    expect(
      DefaultFirebaseOptions.android.messagingSenderId,
      config['project_info']['project_number'],
    );
  });
}
