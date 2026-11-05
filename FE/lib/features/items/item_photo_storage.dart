import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_exception.dart';
import 'item_photo.dart';

/// Firebase ID 토큰은 사진 API에만 전달한다. Supabase 관리자 키는 앱에 없다.
class ItemPhotoStorage {
  ItemPhotoStorage({
    required Future<String?> Function() token,
    required String? Function() currentUserId,
    http.Client? client,
    SharedPreferencesAsync? preferences,
  }) : _token = token,
       _currentUserId = currentUserId,
       _client = client ?? http.Client(),
       _preferences = preferences;

  static const projectUrl = String.fromEnvironment(
    'FINDIT_PHOTO_URL',
    defaultValue: 'https://gptlqmfktwccqchwkmmj.supabase.co',
  );
  final Future<String?> Function() _token;
  final String? Function() _currentUserId;
  final http.Client _client;
  final SharedPreferencesAsync? _preferences;
  late final SharedPreferencesAsync _prefs =
      _preferences ?? SharedPreferencesAsync();
  bool _cleaning = false;

  Future<Map<String, dynamic>> _request(
    String method,
    Map<String, String> query, {
    SelectedItemPhoto? photo,
    String? expectedUserId,
  }) async {
    try {
      final uid = _currentUserId();
      if (uid == null || (expectedUserId != null && uid != expectedUserId)) {
        throw const AppException(
          AppErrorCode.validation,
          '로그인 계정이 변경되었어요. 다시 시도해 주세요.',
        );
      }
      final token = await _token();
      if (_currentUserId() != uid) {
        throw const AppException(
          AppErrorCode.validation,
          '로그인 계정이 변경되었어요. 다시 시도해 주세요.',
        );
      }
      if (token == null) {
        throw const AppException(AppErrorCode.validation, '이메일 인증 후 이용해 주세요.');
      }
      final uri = Uri.parse(
        '$projectUrl/functions/v1/item-photos',
      ).replace(queryParameters: query);
      final request = http.Request(method, uri)
        ..headers['Authorization'] = 'Bearer $token';
      if (photo != null) {
        request.headers['Content-Type'] = photo.contentType!;
        request.bodyBytes = photo.bytes;
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AppException(
          response.statusCode == 409
              ? AppErrorCode.conflict
              : AppErrorCode.unavailable,
          switch (response.statusCode) {
            401 || 403 => '사진을 이용할 권한이 없어요. 로그인 상태를 확인해 주세요.',
            413 => '사진은 5MB 이하로 선택해 주세요.',
            415 => 'JPG 또는 PNG 사진을 선택해 주세요.',
            409 => '게시글에서 사용 중인 사진이에요.',
            429 => '사진 저장 한도에 도달했어요. 잠시 후 다시 시도해 주세요.',
            _ => '사진 요청을 완료하지 못했어요. 연결 상태를 확인하고 다시 시도해 주세요.',
          },
        );
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (error) {
      if (error is AppException) rethrow;
      throw const AppException(
        AppErrorCode.unavailable,
        '사진 요청을 완료하지 못했어요. 연결 상태를 확인하고 다시 시도해 주세요.',
      );
    }
  }

  Future<void> _operations = Future.value();
  Future<T> _exclusive<T>(Future<T> Function() task) {
    final result = _operations.catchError((Object _) {}).then((_) => task());
    _operations = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<String> upload(
    String itemId,
    SelectedItemPhoto photo, {
    String? ownerId,
  }) => _exclusive(() async {
    final expected = ownerId == null
        ? null
        : '$ownerId/$itemId/${photo.hash}.${photo.contentType == 'image/png' ? 'png' : 'jpg'}';
    if (expected != null) {
      // Reserve cleanup before sending: a timed-out request can still have reached Storage.
      // The delay and serialization keep another list's cleanup away from in-flight saves.
      await _queue(ownerId!, expected, const Duration(hours: 1));
    }
    final path =
        (await _request(
              'POST',
              {'itemId': itemId},
              photo: photo,
              expectedUserId: ownerId,
            ))['path']
            as String;
    if (expected != null && path != expected) {
      throw const AppException(
        AppErrorCode.configuration,
        '사진 저장 경로를 확인하지 못했어요.',
      );
    }
    return path;
  });

  Future<String> signedUrl(String path) async =>
      (await _request('GET', {'path': path}))['url'] as String;

  String _key(String uid) => 'findit.photoCleanup.$uid';
  Future<Map<String, dynamic>> _pending(String uid) async {
    final raw = await _prefs.getString(_key(uid));
    if (raw == null) return {};
    final Map<String, dynamic> decoded;
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic>) return {};
      decoded = value;
    } on FormatException {
      return {};
    }
    final pathPattern = RegExp(
      '^${RegExp.escape(uid)}/[A-Za-z0-9_-]{1,128}/[a-f0-9]{64}\\.(jpg|png)\$',
    );
    return Map.fromEntries(
      decoded.entries.where((entry) {
        final readyAt = entry.value;
        return pathPattern.hasMatch(entry.key) &&
            readyAt is num &&
            readyAt.isFinite &&
            readyAt >= 0;
      }),
    );
  }

  Future<void> _queue(String uid, String path, Duration delay) async {
    final paths = await _pending(uid);
    paths[path] = DateTime.now().add(delay).millisecondsSinceEpoch;
    await _prefs.setString(_key(uid), jsonEncode(paths));
  }

  Future<void> queueCleanup(String uid, String path) =>
      _exclusive(() => _queue(uid, path, Duration.zero));

  Future<void> markPublished(String uid, String path) => _exclusive(() async {
    final paths = await _pending(uid)
      ..remove(path);
    await _prefs.setString(_key(uid), jsonEncode(paths));
  });

  /// Account-scoped, durable best-effort deletion. The API also refuses live references.
  Future<void> retryCleanup(String uid) async {
    if (_cleaning) return;
    _cleaning = true;
    try {
      await _exclusive(() async {
        final paths = await _pending(uid);
        for (final path in paths.keys.toList()) {
          if ((paths[path] as num) > DateTime.now().millisecondsSinceEpoch) {
            continue;
          }
          try {
            await _request('DELETE', {'path': path}, expectedUserId: uid);
          } on AppException catch (error) {
            // A live reference is not garbage. Future edit/delete operations
            // enqueue it again if it stops being used.
            if (error.code != AppErrorCode.conflict) break;
          } catch (_) {
            // Stop this batch on failure: do not hold uploads behind N timeouts.
            break;
          }
          paths.remove(path);
          await _prefs.setString(_key(uid), jsonEncode(paths));
        }
      });
    } finally {
      _cleaning = false;
    }
  }
}
