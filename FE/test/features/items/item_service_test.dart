import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/item_service.dart';

ItemDraft _draft({String title = '검은 지갑'}) => ItemDraft(
  type: ItemType.lost,
  category: ItemCategory.wallet,
  title: title,
  description: '카드가 들어 있어요.',
  location: '테스트 장소',
  occurredAt: DateTime.utc(2020),
  handoffInfo: '테스트 공용 채널에서 확인해 주세요.',
);

void main() {
  late FakeFirebaseFirestore db;
  late _Session auth;
  late ItemService service;
  setUp(() {
    db = FakeFirebaseFirestore();
    auth = _Session();
    service = ItemService(firestore: db, auth: auth);
  });

  test('등록은 필드 정리·Enum·Timestamp를 저장하고 동일 ID 재시도는 중복 생성하지 않는다', () async {
    final id = service.newItemId();
    await service.create(
      authorId: 'a',
      draft: _draft(title: ' 검은 지갑 '),
      itemId: id,
    );
    final first = (await db.collection('items').doc(id).get()).data()!;
    expect(first['title'], '검은 지갑');
    expect(first['type'], 'LOST');
    expect(first['category'], 'WALLET');
    expect(first['authorNickname'], '학생');
    expect(first['occurredAt'], isA<Timestamp>());
    expect(first['createdAt'], isA<Timestamp>());
    await service.create(authorId: 'a', draft: _draft(), itemId: id);
    expect((await db.collection('items').get()).docs.length, 1);
    expect(
      (await db.collection('items').doc(id).get()).data()!['createdAt'],
      first['createdAt'],
    );
    await expectLater(
      service.create(
        authorId: 'a',
        draft: _draft(title: '다른 물품'),
        itemId: id,
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('미인증·작성자 위조·잘못된 입력은 쓰기 전에 거절한다', () async {
    auth.user = _User(verified: false);
    await expectLater(
      service.create(authorId: 'a', draft: _draft()),
      throwsA(isA<AppException>()),
    );
    auth.user = _User();
    await expectLater(
      service.create(authorId: 'b', draft: _draft()),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      service.create(
        authorId: 'a',
        draft: _draft(title: ' '),
      ),
      throwsA(isA<AppException>()),
    );
    expect((await db.collection('items').get()).docs, isEmpty);
  });

  test('목록·내 게시글·상세는 SDK 타입을 모델로 변환한다', () async {
    final id = await service.create(authorId: 'a', draft: _draft());
    final page = await service.watchItems(authorId: 'a').first;
    expect(page.items.single.id, id);
    expect(page.items.single.category, ItemCategory.wallet);
    expect(page.isFromCache, isFalse);
    expect((await service.watchItems(authorId: 'b').first).items, isEmpty);
    expect((await service.getItem(id))!.id, id);
    expect(await service.getItem('missing'), isNull);
    expect(
      (await service.watchItem(id).first)!.handoffInfo,
      _draft().handoffInfo,
    );
    expect(await service.watchItem('missing').first, isNull);
  });

  test('잘못된 저장 데이터는 누락시키지 않고 형식 오류로 전달한다', () async {
    await db.collection('items').doc('bad').set({
      'createdAt': Timestamp.now(),
      'category': 'UNKNOWN',
    });
    await expectLater(service.watchItems().first, throwsA(isA<AppException>()));
  });

  test('작성자 변경은 트랜잭션으로 검사하고 완료 후 수정·재개방을 허용하지 않는다', () async {
    final id = await service.create(authorId: 'a', draft: _draft());
    auth.user = _User(uid: 'b');
    await expectLater(
      service.update(itemId: id, draft: _draft()),
      throwsA(isA<AppException>()),
    );
    await expectLater(service.delete(id), throwsA(isA<AppException>()));
    await expectLater(service.complete(id), throwsA(isA<AppException>()));
    auth.user = _User();
    await service.update(
      itemId: id,
      draft: _draft(title: '수정된 지갑'),
    );
    await service.complete(id);
    expect(
      (await service
              .watchItem(id)
              .firstWhere((item) => item?.status == ItemStatus.completed))!
          .status,
      ItemStatus.completed,
    );
    await expectLater(
      service.update(itemId: id, draft: _draft()),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppErrorCode.conflict,
        ),
      ),
    );
    await expectLater(service.complete(id), throwsA(isA<AppException>()));
    await service.delete(id);
    expect(
      await service.watchItem(id).firstWhere((item) => item == null),
      isNull,
    );
  });
}

class _Session extends Fake implements FirebaseAuth {
  _User? user = _User();
  @override
  User? get currentUser => user;
}

class _User extends Fake implements User {
  _User({this.uid = 'a', this.verified = true});
  @override
  final String uid;
  final bool verified;
  @override
  bool get emailVerified => verified;
  @override
  String get displayName => '학생';
}
