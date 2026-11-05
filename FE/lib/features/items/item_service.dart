import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_exception.dart';
import 'item.dart';
import 'item_draft.dart';
import 'item_validators.dart';
import 'item_photo.dart';
import 'item_photo_storage.dart';

class ItemService {
  ItemService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ItemPhotoStorage? photoStorage,
  }) : _firestore = firestore,
       _auth = auth,
       _photoStorage = photoStorage;

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;
  final ItemPhotoStorage? _photoStorage;
  late final ItemPhotoStorage _photos =
      _photoStorage ??
      ItemPhotoStorage(
        token: () async => _requireUser().getIdToken(),
        currentUserId: () => _session.currentUser?.uid,
      );

  Future<String> uploadPhoto(String itemId, SelectedItemPhoto photo) async {
    final uid = _requireUser().uid;
    return _photos.upload(itemId, photo, ownerId: uid);
  }

  Future<void> _published(String uid, String? path) async {
    if (path == null) return;
    try {
      await _photos.markPublished(uid, path);
    } catch (_) {}
  }

  Future<String> photoUrl(String path) {
    _requireUser();
    return _photos.signedUrl(path);
  }

  Future<void> _cleanup(String uid, String? path) async {
    try {
      if (path != null) await _photos.queueCleanup(uid, path);
      unawaited(_photos.retryCleanup(uid).catchError((Object _) {}));
    } catch (_) {
      // 사진 정리 실패 때문에 이미 확정된 게시글 작업을 실패로 보고하지 않는다.
    }
  }

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  FirebaseAuth get _session => _auth ?? FirebaseAuth.instance;
  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  String newItemId() => _items.doc().id;

  Stream<ItemPage> watchItems({String? authorId, ItemListQuery? options}) {
    final user = _requireUser();
    unawaited(_cleanup(user.uid, null));
    Query<Map<String, dynamic>> query = _items;
    if (authorId != null) query = query.where('authorId', isEqualTo: authorId);
    if (options != null) {
      if (options.limit != null && options.limit! < 1) {
        throw const AppException(AppErrorCode.validation, '조회 범위를 확인해 주세요.');
      }
      if (options.onlyOpen) query = query.where('status', isEqualTo: 'OPEN');
      if (options.type != null) {
        query = query.where('type', isEqualTo: options.type!.code);
      }
      if (options.category != null) {
        query = query.where('category', isEqualTo: options.category!.code);
      }
      query = query
          .orderBy('createdAt', descending: !options.oldestFirst)
          .orderBy(FieldPath.documentId);
      if (options.limit != null) query = query.limit(options.limit! + 1);
    }
    return query
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map(
          (snapshot) => ItemPage(
            items:
                (options?.limit == null
                        ? snapshot.docs
                        : snapshot.docs.take(options!.limit!))
                    .map(_readItem)
                    .toList(),
            isFromCache: snapshot.metadata.isFromCache,
            hasMore:
                options?.limit != null &&
                snapshot.docs.length > options!.limit!,
          ),
        )
        .handleError((Object error) => throw AppException.from(error));
  }

  Stream<Item?> watchItem(String itemId) {
    _requireUser();
    return _items
        .doc(itemId)
        .snapshots(includeMetadataChanges: true)
        .where((doc) => !doc.metadata.hasPendingWrites)
        .map((doc) => doc.exists ? _readItem(doc) : null)
        .handleError((Object error) => throw AppException.from(error));
  }

  Future<Item?> getItem(String itemId) async {
    try {
      _requireUser();
      final doc = await _items
          .doc(itemId)
          .get(const GetOptions(source: Source.server));
      return doc.exists ? _readItem(doc) : null;
    } catch (error) {
      throw AppException.from(error);
    }
  }

  Future<String> create({
    required String authorId,
    required ItemDraft draft,
    String? itemId,
  }) async {
    try {
      final user = _requireUser();
      _validate(draft);
      if (authorId != user.uid) {
        throw const AppException(AppErrorCode.validation, '작성자 정보가 일치하지 않아요.');
      }
      final ref = _items.doc(itemId ?? newItemId());
      _validatePhotoPath(draft, user.uid, ref.id);
      await _db.runTransaction((transaction) async {
        final existing = await transaction.get(ref);
        if (existing.exists) {
          final item = _readItem(existing);
          if (item.authorId != user.uid || !_sameDraft(item, draft)) {
            throw const AppException(
              AppErrorCode.validation,
              '이전 저장 내용이 있어요. 목록에서 확인해 주세요.',
            );
          }
          return;
        }
        transaction.set(ref, {
          ..._draftData(draft),
          'authorId': user.uid,
          'authorNickname': user.displayName ?? '',
          'status': ItemStatus.open.code,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      await _published(user.uid, draft.imagePath);
      return ref.id;
    } catch (error) {
      throw AppException.from(error);
    }
  }

  Future<void> update({
    required String itemId,
    required ItemDraft draft,
  }) async {
    String? previousPath;
    final uid = _requireUser().uid;
    await _change(itemId, (transaction, ref, item) {
      _validate(draft);
      _validatePhotoPath(draft, uid, itemId);
      if (item.status != ItemStatus.open) {
        throw const AppException(AppErrorCode.conflict, '완료된 글은 수정할 수 없어요.');
      }
      previousPath = item.imagePath;
      transaction.update(ref, {
        ..._draftData(draft),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    await _published(uid, draft.imagePath);
    if (previousPath != draft.imagePath) await _cleanup(uid, previousPath);
  }

  Future<void> delete(String itemId) async {
    final uid = _requireUser().uid;
    String? path;
    await _change(itemId, (transaction, ref, item) {
      path = item.imagePath;
      transaction.delete(ref);
    });
    if (path != null) await _cleanup(uid, path);
  }

  Future<void> complete(String itemId) =>
      _change(itemId, (transaction, ref, item) {
        if (item.status != ItemStatus.open) {
          throw const AppException(AppErrorCode.validation, '이미 반환 완료된 글이에요.');
        }
        transaction.update(ref, {
          'status': ItemStatus.completed.code,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  Future<void> _change(
    String itemId,
    void Function(Transaction, DocumentReference<Map<String, dynamic>>, Item)
    change,
  ) async {
    try {
      final user = _requireUser();
      final ref = _items.doc(itemId);
      await _db.runTransaction((transaction) async {
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const AppException(
            AppErrorCode.validation,
            '삭제되었거나 볼 수 없는 게시글이에요.',
          );
        }
        final item = _readItem(snapshot);
        if (item.authorId != user.uid) {
          throw const AppException(
            AppErrorCode.validation,
            '본인 게시글만 변경할 수 있어요.',
          );
        }
        change(transaction, ref, item);
      });
    } catch (error) {
      throw AppException.from(error);
    }
  }

  User _requireUser() {
    final user = _session.currentUser;
    if (user == null || !user.emailVerified) {
      throw const AppException(AppErrorCode.validation, '이메일 인증 후 이용해 주세요.');
    }
    return user;
  }

  void _validatePhotoPath(ItemDraft draft, String uid, String itemId) {
    final path = draft.imagePath;
    if (path != null &&
        !RegExp(
          '^${RegExp.escape(uid)}/${RegExp.escape(itemId)}/[a-f0-9]{64}\\.(jpg|png)\$',
        ).hasMatch(path)) {
      throw const AppException(
        AppErrorCode.validation,
        '사진 정보가 올바르지 않아요. 다시 선택해 주세요.',
      );
    }
  }

  void _validate(ItemDraft draft) {
    final error = ItemValidators.draft(draft);
    if (error != null) throw AppException(AppErrorCode.validation, error);
  }

  Map<String, dynamic> _draftData(ItemDraft draft) => {
    'type': draft.type.code,
    'category': draft.category.code,
    'title': draft.title.trim(),
    'description': draft.description.trim(),
    'location': draft.location.trim(),
    'occurredAt': Timestamp.fromDate(draft.occurredAt),
    'handoffInfo': draft.handoffInfo.trim(),
    'imagePath': draft.imagePath,
  };

  bool _sameDraft(Item item, ItemDraft draft) =>
      item.imagePath == draft.imagePath &&
      item.type == draft.type &&
      item.category == draft.category &&
      item.title == draft.title.trim() &&
      item.description == draft.description.trim() &&
      item.location == draft.location.trim() &&
      item.handoffInfo == draft.handoffInfo.trim() &&
      item.occurredAt.isAtSameMomentAs(draft.occurredAt);

  Item _readItem(DocumentSnapshot<Map<String, dynamic>> doc) {
    try {
      final data = doc.data()!;
      return Item(
        id: doc.id,
        imagePath: data['imagePath'] as String?,
        authorId: data['authorId'] as String,
        authorNickname: data['authorNickname'] as String,
        type: ItemType.values.singleWhere((e) => e.code == data['type']),
        category: ItemCategory.values.singleWhere(
          (e) => e.code == data['category'],
        ),
        status: ItemStatus.values.singleWhere((e) => e.code == data['status']),
        title: data['title'] as String,
        description: data['description'] as String,
        location: data['location'] as String,
        handoffInfo: data['handoffInfo'] as String,
        occurredAt: (data['occurredAt'] as Timestamp).toDate(),
        createdAt: (data['createdAt'] as Timestamp).toDate(),
        updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      );
    } catch (_) {
      throw const AppException(
        AppErrorCode.validation,
        '게시글 형식이 올바르지 않아요. 관리자에게 문의해 주세요.',
      );
    }
  }
}
