import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_exception.dart';
import 'item.dart';
import 'item_draft.dart';
import 'item_validators.dart';

class ItemService {
  ItemService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore,
      _auth = auth;

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  FirebaseAuth get _session => _auth ?? FirebaseAuth.instance;
  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');

  String newItemId() => _items.doc().id;

  Stream<ItemPage> watchItems({String? authorId}) {
    _requireUser();
    Query<Map<String, dynamic>> query = _items;
    if (authorId != null) query = query.where('authorId', isEqualTo: authorId);
    // MVP 전체 데이터가 검색 대상이다. limit로 검색 범위를 잘라내지 않는다.
    return query
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map(
          (snapshot) => ItemPage(
            items: snapshot.docs.map(_readItem).toList(),
            isFromCache: snapshot.metadata.isFromCache,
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
      return ref.id;
    } catch (error) {
      throw AppException.from(error);
    }
  }

  Future<void> update({required String itemId, required ItemDraft draft}) =>
      _change(itemId, (transaction, ref, item) {
        _validate(draft);
        if (item.status != ItemStatus.open) {
          throw const AppException(AppErrorCode.conflict, '완료된 글은 수정할 수 없어요.');
        }
        transaction.update(ref, {
          ..._draftData(draft),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  Future<void> delete(String itemId) =>
      _change(itemId, (transaction, ref, _) => transaction.delete(ref));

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
  };

  bool _sameDraft(Item item, ItemDraft draft) =>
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
