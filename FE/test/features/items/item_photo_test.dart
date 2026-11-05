import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:findit/features/items/screens/item_form_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/items/controllers/item_form_controller.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/item_photo.dart';
import 'package:findit/features/items/item_photo_storage.dart';

import '../../support/fake_item_service.dart';

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a/8sAAAAASUVORK5CYII=',
);
ItemDraft draft({String? path}) => ItemDraft(
  type: ItemType.lost,
  category: ItemCategory.other,
  title: '사진 테스트',
  description: '테스트 물품',
  location: '테스트 장소',
  occurredAt: DateTime.utc(2020),
  handoffInfo: '테스트 담당자',
  imagePath: path,
);

void main() {
  test('리뷰: 정리 통신 실패 시 남은 사진을 보존하고 한 번만 요청한다', () async {
    final preferences = _MemoryPreferences();
    var deletes = 0;
    final photo = SelectedItemPhoto(png);
    final storage = ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => 'token',
      preferences: preferences,
      client: MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({'path': 'a/new/${photo.hash}.png'}),
            200,
          );
        }
        deletes++;
        return http.Response('{}', 503);
      }),
    );
    for (final id in ['one', 'two', 'three']) {
      await storage.queueCleanup('a', 'a/$id/${photo.hash}.png');
    }
    await storage.retryCleanup('a');
    expect(deletes, 1);
    expect(
      jsonDecode(preferences.values['findit.photoCleanup.a']!),
      hasLength(3),
    );
    expect(
      await storage.upload('new', photo, ownerId: 'a'),
      'a/new/${photo.hash}.png',
    );
  });

  test('리뷰: 사용 중인 사진의 오래된 정리 기록은 제거하고 다른 사진 정리를 계속한다', () async {
    final preferences = _MemoryPreferences();
    final hash = SelectedItemPhoto(png).hash;
    final live = 'a/live/$hash.png';
    final unused = 'a/unused/$hash.png';
    final requests = <String>[];
    final storage = ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => 'token',
      preferences: preferences,
      client: MockClient((request) async {
        final path = request.url.queryParameters['path']!;
        requests.add(path);
        return http.Response('{}', path == live ? 409 : 200);
      }),
    );
    await storage.queueCleanup('a', live);
    await storage.queueCleanup('a', unused);
    await storage.retryCleanup('a');
    expect(requests, [live, unused]);
    expect(preferences.values['findit.photoCleanup.a'], '{}');
  });

  test('리뷰: 손상된 정리 기록이 새 업로드를 막거나 타인 경로 삭제를 유발하지 않는다', () async {
    final photo = SelectedItemPhoto(png);
    for (final raw in [
      'broken JSON',
      '[]',
      jsonEncode({
        'a/bad/${photo.hash}.png': 'invalid time',
        'b/other/${photo.hash}.png': 0,
        'a/invalid/photo.png': 0,
        'a/valid/${photo.hash}.png': 0,
      }),
    ]) {
      final preferences = _MemoryPreferences();
      preferences.values['findit.photoCleanup.a'] = raw;
      final deleted = <String>[];
      final storage = ItemPhotoStorage(
        currentUserId: () => 'a',
        token: () async => 'token',
        preferences: preferences,
        client: MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({'path': 'a/new/${photo.hash}.png'}),
              200,
            );
          }
          deleted.add(request.url.queryParameters['path']!);
          return http.Response('{}', 200);
        }),
      );
      expect(
        await storage.upload('new', photo, ownerId: 'a'),
        'a/new/${photo.hash}.png',
      );
      await storage.retryCleanup('a');
      expect(
        deleted,
        raw.startsWith('{') ? ['a/valid/${photo.hash}.png'] : isEmpty,
      );
    }
  });
  test('QA: 토큰 대기 중 계정이 바뀌면 이전 사진을 새 계정으로 보내지 않는다', () async {
    var uid = 'a';
    final requested = Completer<void>();
    final token = Completer<String?>();
    var requests = 0;
    final photo = SelectedItemPhoto(png);
    final storage = ItemPhotoStorage(
      currentUserId: () => uid,
      token: () {
        requested.complete();
        return token.future;
      },
      preferences: _MemoryPreferences(),
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({'path': 'b/one/${photo.hash}.png'}),
          200,
        );
      }),
    );
    final upload = storage.upload('one', photo, ownerId: uid);
    await requested.future;
    uid = 'b';
    token.complete('token-$uid');
    Object? error;
    try {
      await upload;
    } catch (e) {
      error = e;
    }
    expect(requests, 0);
    expect(error, isA<AppException>());
  });
  test('QA: 소유 정보 없는 이전 선택 사진은 자동 복구하지 않는다', () async {
    final native = _NativePicker();
    final picker = ItemPhotoPicker(
      picker: native,
      ownerId: 'a',
      preferences: _MemoryPreferences(),
    );
    expect(await picker.recover(), isNull);
    expect(native.recoveryCalls, 0);
  });
  test('QA: 폼 종료 후 업로드가 끝나도 새 게시글을 저장하지 않는다', () async {
    final service = _UploadGateService();
    addTearDown(service.close);
    final controller = ItemFormController(service);
    final save = controller.save(
      authorId: 'a',
      draft: draft(),
      photo: SelectedItemPhoto(png),
    );
    await service.started.future;
    controller.dispose();
    service.upload.complete('a/one/fixture.png');
    expect(await save, isFalse);
    expect(service.createCalls, 0);
  });

  test('QA: 복구 사진은 같은 계정·게시글에만 한 번 전달한다', () async {
    final preferences = _MemoryPreferences();
    const key = 'findit.photoPicker.pending';
    await preferences.setString(
      key,
      jsonEncode({
        'ownerId': 'a',
        'itemId': 'one',
        'selectionId': 'old-selection',
      }),
    );
    final native = _NativePicker();
    ItemPhotoPicker picker(String owner, String? itemId) => ItemPhotoPicker(
      ownerId: owner,
      itemId: itemId,
      picker: native,
      preferences: preferences,
    );
    expect(await picker('b', 'one').recover(), isNull);
    expect(await picker('a', null).recover(), isNull);
    expect(await picker('a', 'two').recover(), isNull);
    expect(native.recoveryCalls, 0);
    expect((await picker('a', 'one').recover())!.bytes, png);
    expect(native.recoveryCalls, 1);
    expect(await picker('a', 'one').recover(), isNull);
    expect(native.recoveryCalls, 1);
  });
  test('QA: 선택 전 소유 정보를 기록하고 취소할 때 새 선택 기록을 지우지 않는다', () async {
    for (final newerSelection in [false, true]) {
      final preferences = _MemoryPreferences();
      final native = _NativePicker();
      final picker = ItemPhotoPicker(
        ownerId: 'a',
        itemId: 'one',
        picker: native,
        preferences: preferences,
      );
      final selection = picker.pick();
      await native.pickStarted.future;
      final record =
          jsonDecode(preferences.values.values.single) as Map<String, dynamic>;
      expect(record['ownerId'], 'a');
      expect(record['itemId'], 'one');
      if (newerSelection) {
        await preferences.setString(
          'findit.photoPicker.pending',
          jsonEncode({
            'ownerId': 'b',
            'itemId': 'two',
            'selectionId': 'new-selection',
          }),
        );
      }
      native.pickResult.complete(null);
      expect(await selection, isNull);
      if (newerSelection) {
        expect(
          jsonDecode(preferences.values.values.single)['selectionId'],
          'new-selection',
        );
      } else {
        expect(preferences.values, isEmpty);
      }
    }
  });

  test('진행 중 사진은 지연 정리하고 저장 성공 시 대기 기록을 제거한다', () async {
    final preferences = _MemoryPreferences();
    var deletes = 0;
    final photo = SelectedItemPhoto(png);
    final path = 'a/one/${photo.hash}.png';
    final storage = ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => 'token',
      preferences: preferences,
      client: MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(jsonEncode({'path': path}), 200);
        }
        deletes++;
        return http.Response('{}', 200);
      }),
    );
    expect(await storage.upload('one', photo, ownerId: 'a'), path);
    await storage.retryCleanup('a');
    expect(deletes, 0);
    expect(preferences.values.values.single, contains(path));
    await storage.markPublished('a', path);
    expect(preferences.values.values.single, '{}');
  });
  test('삭제 실패 기록은 재시작 후 재시도하며 다른 계정의 기록을 건드리지 않는다', () async {
    final preferences = _MemoryPreferences();
    var fail = true;
    final deleted = <String>[];
    final hash = SelectedItemPhoto(png).hash;
    final ownPath = 'a/one/$hash.png';
    final otherPath = 'b/two/$hash.png';
    ItemPhotoStorage make() => ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => 'token-a',
      preferences: preferences,
      client: MockClient((request) async {
        if (fail) return http.Response('{}', 503);
        deleted.add(request.url.queryParameters['path']!);
        return http.Response('{}', 200);
      }),
    );
    final first = make();
    await first.queueCleanup('a', ownPath);
    await first.queueCleanup('b', otherPath);
    await first.retryCleanup('a');
    expect(preferences.values['findit.photoCleanup.a'], contains(ownPath));
    fail = false;
    await make().retryCleanup('a');
    expect(deleted, [ownPath]);
    expect(preferences.values['findit.photoCleanup.a'], '{}');
    expect(preferences.values['findit.photoCleanup.b'], contains(otherPath));
  });

  testWidgets('사진 선택 취소는 미리보기를 유지하고 제거하면 빈 선택창으로 돌아간다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    final service = FakeItemService();
    addTearDown(service.close);
    final picker = _Picker();
    await tester.pumpWidget(
      MaterialApp(
        home: ItemFormScreen(
          itemService: service,
          authorId: 'a',
          photoPicker: picker,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-photo-pick')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('선택한 물품 사진'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image).last).fit, BoxFit.contain);
    picker.result = null;
    await tester.tap(find.text('사진 변경'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('선택한 물품 사진'), findsOneWidget);
    await tester.tap(find.text('사진 제거'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('item-photo-pick')), findsOneWidget);
    expect(find.bySemanticsLabel('선택한 물품 사진'), findsNothing);
  });

  test('사진은 JPG/PNG·5MB까지만 허용하며 같은 내용의 해시는 같다', () {
    expect(SelectedItemPhoto(png).contentType, 'image/png');
    final limitPhoto = Uint8List(SelectedItemPhoto.maxBytes)..setAll(0, png);
    expect(SelectedItemPhoto(limitPhoto).bytes.length, 5242880);
    expect(
      () => SelectedItemPhoto(Uint8List(5242881)..setAll(0, png)),
      throwsA(isA<AppException>()),
    );
    expect(SelectedItemPhoto(png).hash, SelectedItemPhoto(png.slice()).hash);
    for (final bytes in [
      Uint8List(0),
      Uint8List.fromList(utf8.encode('<svg/>')),
      Uint8List(5242881),
    ]) {
      expect(() => SelectedItemPhoto(bytes), throwsA(isA<AppException>()));
    }
  });
  test('업로드 실패는 글을 만들지 않고 재시도 시 같은 게시글 ID를 사용한다', () async {
    final service = _PhotoService();
    addTearDown(service.close);
    final controller = ItemFormController(service);
    addTearDown(controller.dispose);
    final photo = SelectedItemPhoto(png);
    expect(
      await controller.save(authorId: 'a', draft: draft(), photo: photo),
      isFalse,
    );
    expect(service.createCalls, 0);
    service.fail = false;
    expect(
      await controller.save(authorId: 'a', draft: draft(), photo: photo),
      isTrue,
    );
    expect(service.ids.toSet().length, 1);
    final item = await service.getItem(controller.savedItemId!);
    expect(item!.imagePath, contains(photo.hash));
    expect(
      await controller.save(authorId: 'a', itemId: item.id, draft: draft()),
      isTrue,
    );
    expect((await service.getItem(item.id))!.imagePath, isNull);
  });
  test('사진 API는 매 요청의 Firebase 토큰을 사용하고 비밀 키를 보내지 않는다', () async {
    var token = 'session-a';
    final tokens = <String>[];
    final storage = ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => token,
      client: MockClient((request) async {
        tokens.add(request.headers['Authorization']!);
        expect(request.headers.containsKey('apikey'), isFalse);
        expect(request.url.host, 'gptlqmfktwccqchwkmmj.supabase.co');
        if (request.method == 'POST') {
          expect(request.bodyBytes, png);
          return http.Response(jsonEncode({'path': 'a/one/photo.png'}), 200);
        }
        return http.Response(
          jsonEncode({'url': 'https://example.com/signed'}),
          200,
        );
      }),
    );
    await storage.upload('one', SelectedItemPhoto(png));
    token = 'session-b';
    await storage.signedUrl('a/one/photo.png');
    expect(tokens, ['Bearer session-a', 'Bearer session-b']);
  });
  test('서버의 업로드 실패는 성공 경로를 반환하지 않는다', () async {
    final storage = ItemPhotoStorage(
      currentUserId: () => 'a',
      token: () async => 'token',
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    await expectLater(
      storage.upload('one', SelectedItemPhoto(png)),
      throwsA(isA<AppException>()),
    );
  });
}

class _PhotoService extends FakeItemService {
  bool fail = true;
  final ids = <String>[];
  @override
  Future<String> uploadPhoto(String itemId, SelectedItemPhoto photo) async {
    ids.add(itemId);
    if (fail) throw const AppException(AppErrorCode.unavailable, 'offline');
    return super.uploadPhoto(itemId, photo);
  }
}

extension on Uint8List {
  Uint8List slice() => Uint8List.fromList(this);
}

class _Picker extends ItemPhotoPicker {
  _Picker() : super(ownerId: 'a');
  SelectedItemPhoto? result = SelectedItemPhoto(png);
  @override
  Future<SelectedItemPhoto?> pick() async => result;
  @override
  Future<SelectedItemPhoto?> recover() async => null;
}

class _MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final Map<String, String> values = {};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

class _NativePicker extends Fake implements ImagePicker {
  int recoveryCalls = 0;
  final pickStarted = Completer<void>();
  final pickResult = Completer<XFile?>();
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) {
    pickStarted.complete();
    return pickResult.future;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async {
    recoveryCalls++;
    return LostDataResponse(files: [XFile.fromData(png, name: 'photo.png')]);
  }
}

class _UploadGateService extends FakeItemService {
  final started = Completer<void>();
  final upload = Completer<String>();
  @override
  Future<String> uploadPhoto(String itemId, SelectedItemPhoto photo) {
    started.complete();
    return upload.future;
  }
}
