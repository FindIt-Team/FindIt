import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:findit/app/firebase_initializer.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/item_photo.dart';
import 'package:findit/features/items/item_photo_storage.dart';
import 'package:findit/features/items/item_service.dart';
import 'package:findit/main.dart' as app;

/// Uses the existing verified test session. Only its newly generated scratch
/// post and generated fixture photos are changed/removed. Never logs tokens/URLs.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode || !const bool.fromEnvironment('FINDIT_LIVE_PHOTO_PROBE')) {
    app.main();
    return;
  }
  String? id;
  String? path;
  String? secondPath;
  final storage = ItemPhotoStorage(
    currentUserId: () => FirebaseAuth.instance.currentUser?.uid,
    token: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
  );
  final service = ItemService(photoStorage: storage);
  try {
    await initializeFirebase();
    _check(Firebase.app().options.projectId == 'findit-340bc', 'project');
    await FirebaseAuth.instance.currentUser?.reload();
    final user = FirebaseAuth.instance.currentUser;
    _check(user != null && user.emailVerified, 'verified session');
    await user!.getIdToken(true);
    final base = Uri.parse(
      '${ItemPhotoStorage.projectUrl}/functions/v1/item-photos',
    );
    final anonymous = await http.get(base).timeout(const Duration(seconds: 30));
    _check(anonymous.statusCode == 401, 'anonymous denied');
    final forged = await http
        .get(base, headers: {'Authorization': 'Bearer forged'})
        .timeout(const Duration(seconds: 30));
    _check(forged.statusCode == 401, 'forged token denied');
    debugPrint('[Live photos] PASS: anonymous and forged token rejected.');
    final checkedToken = await user.getIdToken();
    final authCheck = await http
        .get(
          base.replace(
            queryParameters: {
              'path': '${user.uid}/${service.newItemId()}/${'0' * 64}.png',
            },
          ),
          headers: {'Authorization': 'Bearer $checkedToken'},
        )
        .timeout(const Duration(seconds: 30));
    _check(
      authCheck.statusCode == 404,
      'valid Firebase token accepted, missing image denied',
    );
    debugPrint(
      '[Live photos] PASS: current Firebase token accepted by final verifier.',
    );
    if (const bool.fromEnvironment('FINDIT_PHOTO_AUTH_ONLY')) {
      const key = 'findit.qa.photoScopePreference';
      final preferences = SharedPreferencesAsync();
      try {
        await preferences.setString(key, 'scope-check');
        _check(
          await preferences.getString(key) == 'scope-check',
          'native preferences read/write',
        );
      } finally {
        await preferences.remove(key);
      }
      _check(
        await preferences.getString(key) == null,
        'native preferences cleanup',
      );
      debugPrint(
        '[Live photos] PASS: native photo-scope preferences write/read/remove.',
      );
      final page = await FirebaseFirestore.instance
          .collection('items')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 30));
      final photos = page.docs
          .map((doc) => doc.data()['imagePath'])
          .whereType<String>();
      if (photos.isNotEmpty) {
        final signedUrl = await service.photoUrl(photos.first);
        final response = await http
            .get(Uri.parse(signedUrl))
            .timeout(const Duration(seconds: 30));
        _check(
          response.statusCode == 200 &&
              response.bodyBytes.isNotEmpty &&
              response.bodyBytes.length <= SelectedItemPhoto.maxBytes,
          'production photo download',
        );
        debugPrint(
          '[Live photos] PASS: production photo read with session-bound client.',
        );
      } else {
        debugPrint(
          '[Live photos] SKIP: no published photo for read-only check.',
        );
      }
      app.main();
      return;
    }
    id = service.newItemId();
    final photo = SelectedItemPhoto(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a/8sAAAAASUVORK5CYII=',
      ),
    );
    path = await service.uploadPhoto(id, photo);
    _check(await service.uploadPhoto(id, photo) == path, 'idempotent upload');
    final title = 'TEST ONLY - PHOTO ${DateTime.now().millisecondsSinceEpoch}';
    ItemDraft draft(String? photoPath) => ItemDraft(
      type: ItemType.lost,
      category: ItemCategory.other,
      title: title,
      description: 'Generated test fixture only',
      location: 'TEST ONLY - PHOTO PROBE',
      occurredAt: DateTime.utc(2020),
      handoffInfo: 'TEST ONLY - no contact',
      imagePath: photoPath,
    );
    await service.create(authorId: user.uid, itemId: id, draft: draft(path));
    _check((await service.getItem(id))?.imagePath == path, 'published path');
    final url = await service.photoUrl(path);
    final bytes = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 30));
    _check(
      bytes.statusCode == 200 && listEquals(bytes.bodyBytes, photo.bytes),
      'signed image bytes',
    );
    debugPrint(
      '[Live photos] PASS: upload/retry, Firestore reference and private signed download.',
    );
    final token = await user.getIdToken();
    final currentDelete = await http
        .delete(
          base.replace(queryParameters: {'path': path}),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 30));
    _check(
      currentDelete.statusCode == 409,
      'published photo deletion protected',
    );
    final foreign = await http
        .delete(
          base.replace(
            queryParameters: {'path': 'not-this-owner/$id/${photo.hash}.png'},
          ),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 30));
    _check(foreign.statusCode == 403, 'foreign photo deletion denied');
    debugPrint(
      '[Live photos] PASS: current and foreign photo deletion denied.',
    );
    // A distinct valid PNG fixture; selection/replacement must produce a new immutable path.
    final other = SelectedItemPhoto(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADUlEQVQIHWP4z8AAAAMBAQAY3Y2wAAAAAElFTkSuQmCC',
      ),
    );
    secondPath = await service.uploadPhoto(id, other);
    _check(secondPath != path, 'new photo version');
    await service.update(itemId: id, draft: draft(secondPath));
    _check(
      (await service.getItem(id))?.imagePath == secondPath,
      'replacement published',
    );
    final oldRead = await http
        .get(
          base.replace(queryParameters: {'path': path}),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 30));
    _check(oldRead.statusCode == 404, 'old photo no longer signable');
    await service.update(itemId: id, draft: draft(null));
    _check((await service.getItem(id))?.imagePath == null, 'photo removed');
    debugPrint(
      '[Live photos] PASS: replacement/removal and stale image URL denial.',
    );
    await service.delete(id);
    _check(await service.getItem(id) == null, 'scratch absent');
    await storage.queueCleanup(user.uid, path);
    await storage.queueCleanup(user.uid, secondPath);
    await storage.retryCleanup(user.uid);
    debugPrint(
      '[Live photos] PASS: scratch post deleted and photo cleanup retried.',
    );
  } catch (error) {
    debugPrint(
      '[Live photos] FAIL: ${error is FirebaseException
          ? error.code
          : error is AppException
          ? error.message
          : error is StateError
          ? error.message
          : error.runtimeType}',
    );
  } finally {
    if (id != null) {
      try {
        final existing = await service.getItem(id);
        if (existing != null &&
            existing.location == 'TEST ONLY - PHOTO PROBE' &&
            existing.title.startsWith('TEST ONLY - PHOTO ')) {
          await service.delete(id);
        }
      } catch (_) {
        debugPrint('[Live photos] Scratch cleanup needs retry.');
      }
    }
  }
  app.main();
}

void _check(bool value, String label) {
  if (!value) throw StateError('Check failed: $label');
}
