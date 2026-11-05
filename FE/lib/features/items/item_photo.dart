import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_exception.dart';

/// 선택 파일은 저장 성공 전까지 메모리에 보관한다. 서버에는 JPEG/PNG 1장만 보낸다.
class SelectedItemPhoto {
  SelectedItemPhoto(Uint8List data)
    : bytes = Uint8List.fromList(data).asUnmodifiableView() {
    if (bytes.isEmpty || bytes.length > maxBytes || contentType == null) {
      throw const AppException(
        AppErrorCode.validation,
        '사진은 5MB 이하의 JPG 또는 PNG 파일로 선택해 주세요.',
      );
    }
  }

  static const maxBytes = 5 * 1024 * 1024;
  final Uint8List bytes;
  String get hash => sha256.convert(bytes).toString();
  String? get contentType {
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= 8 &&
        List.generate(8, (i) => bytes[i] == png[i]).every((v) => v)) {
      return 'image/png';
    }
    return null;
  }
}

class ItemPhotoPicker {
  ItemPhotoPicker({
    required this.ownerId,
    this.itemId,
    ImagePicker? picker,
    SharedPreferencesAsync? preferences,
  }) : _picker = picker ?? ImagePicker(),
       _preferences = preferences;
  final String ownerId;
  final String? itemId;
  final ImagePicker _picker;
  final SharedPreferencesAsync? _preferences;
  late final SharedPreferencesAsync _prefs =
      _preferences ?? SharedPreferencesAsync();
  static const _pendingKey = 'findit.photoPicker.pending';
  static int _sequence = 0;
  static Future<void>? _metadataOperations;

  Future<T> _metadata<T>(Future<T> Function() task) async {
    final previous = _metadataOperations;
    final done = Completer<void>();
    _metadataOperations = done.future;
    try {
      if (previous != null) await previous;
      return await task();
    } finally {
      done.complete();
      if (identical(_metadataOperations, done.future)) {
        _metadataOperations = null;
      }
    }
  }

  Future<Map<String, dynamic>?> _pending() async {
    final raw = await _prefs.getString(_pendingKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> _clearIfCurrent(String selectionId) async {
    final pending = await _pending();
    if (pending?['selectionId'] == selectionId) {
      await _prefs.remove(_pendingKey);
    }
  }

  Future<SelectedItemPhoto?> pick() async {
    final selectionId =
        '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    await _metadata(
      () => _prefs.setString(
        _pendingKey,
        jsonEncode({
          'selectionId': selectionId,
          'ownerId': ownerId,
          'itemId': itemId,
        }),
      ),
    );
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      return file == null ? null : await _read(file);
    } finally {
      await _metadata(() => _clearIfCurrent(selectionId));
    }
  }

  Future<SelectedItemPhoto?> recover() => _metadata(() async {
    Map<String, dynamic>? pending;
    // Without trusted local ownership metadata, do not restore a cached photo.
    try {
      pending = await _pending();
    } catch (_) {
      return null;
    }
    if (pending == null ||
        pending['ownerId'] != ownerId ||
        pending['itemId'] != itemId ||
        pending['selectionId'] is! String) {
      return null;
    }
    final selectionId = pending['selectionId'] as String;
    try {
      final lost = await _picker.retrieveLostData();
      if (lost.exception != null) throw lost.exception!;
      final files = lost.files;
      return files == null || files.isEmpty ? null : await _read(files.first);
    } finally {
      await _clearIfCurrent(selectionId);
    }
  });

  Future<SelectedItemPhoto> _read(XFile file) async {
    if (await file.length() > SelectedItemPhoto.maxBytes) {
      throw const AppException(AppErrorCode.validation, '사진은 5MB 이하로 선택해 주세요.');
    }
    return SelectedItemPhoto(await file.readAsBytes());
  }
}
