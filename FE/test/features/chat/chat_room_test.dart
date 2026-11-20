import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:findit/app/app_theme.dart';
import 'package:findit/features/chat/chat_list_screen.dart';
import 'package:findit/features/chat/chat_room_screen.dart';
import 'package:findit/features/chat/chat_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('채팅 목록에 상대 닉네임, 마지막 대화 시간과 미리보기를 표시한다', (tester) async {
    const previewPath = String.fromEnvironment('FINDIT_CHAT_LIST_PREVIEW');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 680);
    addTearDown(tester.view.reset);
    if (previewPath.isNotEmpty) {
      await tester.runAsync(() async {
        final font = FontLoader('NotoSansKR')
          ..addFont(rootBundle.load('assets/fonts/NotoSansKR.ttf'));
        await font.load();
      });
    }
    final db = FakeFirebaseFirestore();
    final rooms = db.collection('chatRooms');
    final now = DateTime.now();
    final room = {
      'itemTitle': '검은 지갑',
      'authorId': 'owner',
      'authorNickname': '작성자',
      'requesterNickname': '문의자',
      'participantIds': ['owner', 'requester'],
    };
    await rooms.doc('recent').set({
      ...room,
      'lastMessage': '안녕하세요.\n지갑을 확인했어요.',
      'updatedAt': Timestamp.fromDate(
        now.subtract(const Duration(minutes: 80)),
      ),
    });
    await rooms.doc('older').set({
      ...room,
      'authorNickname': '다른 작성자',
      'lastMessage': '확인했어요.',
      'updatedAt': Timestamp.fromDate(
        now.subtract(const Duration(days: 2, hours: 1)),
      ),
    });
    for (final (id, nickname, preview, minutesAgo) in [
      ('wallet', '지갑주인', '학생회관 안내데스크에 맡겨뒀어요.', 12),
      ('umbrella', '우산찾기', '내일 점심시간에 확인하러 갈게요.', 190),
      ('earbuds', '도서관이웃', '파란 이어폰 케이스가 맞나요?', 420),
    ]) {
      await rooms.doc(id).set({
        ...room,
        'authorNickname': nickname,
        'lastMessage': preview,
        'updatedAt': Timestamp.fromDate(
          now.subtract(Duration(minutes: minutesAgo)),
        ),
      });
    }

    String? openedRoomId;
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('chat-list-preview'),
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            appBar: AppBar(title: const Text('채팅')),
            body: ChatListScreen(
              service: ChatService(firestore: db),
              userId: 'requester',
              onOpenRoom: (room) => openedRoomId = room.id,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('작성자'), findsOneWidget);
    expect(find.text('1시간 전'), findsOneWidget);
    expect(find.text('2일 전'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(5));
    expect(find.byType(Divider), findsNWidgets(4));
    if (previewPath.isNotEmpty) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('chat-list-preview')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(previewPath).writeAsBytes(data!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    final preview = tester.widget<Text>(find.text('안녕하세요. 지갑을 확인했어요.'));
    expect(preview.maxLines, 1);
    expect(preview.overflow, TextOverflow.ellipsis);
    await tester.tap(find.text('작성자'));
    expect(openedRoomId, 'recent');
    final row = find.widgetWithText(Dismissible, '작성자');
    await tester.drag(row, const Offset(-310, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    await tester.drag(row, const Offset(-310, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '삭제'));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getInt('findit.chat.hidden.requester:recent'),
      isNotNull,
    );
    await rooms.doc('recent').update({
      'lastMessage': '새 답장이 왔어요.',
      'updatedAt': Timestamp.fromDate(now),
    });
    await tester.pumpAndSettle();
    expect(find.text('새 답장이 왔어요.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('같은 사람이 같은 분에 연속 전송하면 마지막 메시지에만 한국어 시간을 표시한다', (tester) async {
    final db = FakeFirebaseFirestore();
    final room = db.collection('chatRooms').doc('room');
    final minute = DateTime(2026, 11, 12, 15, 42);
    await room.set({
      'itemTitle': '검은 지갑',
      'authorId': 'owner',
      'authorNickname': '작성자',
      'requesterNickname': '문의자',
      'lastMessage': '다음 분 메시지',
      'updatedAt': Timestamp.fromDate(minute.add(const Duration(minutes: 1))),
    });

    Future<void> addMessage(String id, String senderId, int seconds) =>
        room.collection('messages').doc(id).set({
          'senderId': senderId,
          'text': id,
          'createdAt': Timestamp.fromDate(
            minute.add(Duration(seconds: seconds)),
          ),
        });

    await addMessage('내 첫 메시지', 'requester', 1);
    await addMessage('내 마지막 메시지', 'requester', 5);
    await addMessage('상대 첫 메시지', 'owner', 10);
    await addMessage('상대 마지막 메시지', 'owner', 15);
    await addMessage('다음 분 메시지', 'owner', 60);

    await tester.pumpWidget(
      MaterialApp(
        home: ChatRoomScreen(
          service: ChatService(firestore: db),
          userId: 'requester',
          roomId: room.id,
          itemTitle: '검은 지갑',
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder timeOn(String messageId, String time) => find.descendant(
      of: find.byKey(ValueKey(messageId)),
      matching: find.text(time),
    );
    expect(timeOn('내 첫 메시지', '오후 3:42'), findsNothing);
    expect(timeOn('내 마지막 메시지', '오후 3:42'), findsOneWidget);
    expect(timeOn('상대 첫 메시지', '오후 3:42'), findsNothing);
    expect(timeOn('상대 마지막 메시지', '오후 3:42'), findsOneWidget);
    expect(timeOn('다음 분 메시지', '오후 3:43'), findsOneWidget);
    expect(find.text('2026년 11월 12일'), findsOneWidget);

    await addMessage('같은 분에 추가한 메시지', 'owner', 65);
    await tester.pumpAndSettle();
    expect(timeOn('다음 분 메시지', '오후 3:43'), findsNothing);
    expect(timeOn('같은 분에 추가한 메시지', '오후 3:43'), findsOneWidget);
  });

  testWidgets('첫 메시지가 대화방을 만들고 작성자의 답장이 실시간으로 나타난다', (tester) async {
    final db = FakeFirebaseFirestore();
    final service = ChatService(firestore: db);
    final roomId = ChatService.inquiryId('item-1', 'requester');
    await db.collection('items').doc('item-1').set({
      'title': '검은 지갑',
      'authorId': 'owner',
      'authorNickname': '작성자',
      'status': 'OPEN',
    });
    await db.collection('users').doc('requester').set({'nickname': '문의자'});

    await tester.pumpWidget(
      MaterialApp(
        home: ChatRoomScreen(
          service: service,
          userId: 'requester',
          roomId: roomId,
          itemTitle: '검은 지갑',
          inquiryItemId: 'item-1',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('작성자에게 첫 메시지를 보내 보세요.'), findsOneWidget);
    expect((await db.collection('chatRooms').get()).docs, isEmpty);

    await tester.enterText(find.byType(TextField), '  지갑 안쪽 색상이 뭔가요?  ');
    await tester.pump();
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pumpAndSettle();
    expect(find.text('지갑 안쪽 색상이 뭔가요?'), findsOneWidget);

    final reply = service.send(
      roomId: roomId,
      userId: 'owner',
      input: '검은색이에요.',
    );
    await tester.pump();
    await reply;
    await tester.pumpAndSettle();
    expect(find.text('검은색이에요.'), findsOneWidget);

    await tester.runAsync(() async {
      final ownerRooms = await service.watchRooms('owner').first;
      expect(ownerRooms.single.id, roomId);
      expect(ownerRooms.single.otherNickname('owner'), '문의자');
      expect(ownerRooms.single.lastMessage, '검은색이에요.');
      expect(await service.watchRooms('outsider').first, isEmpty);
      expect((await db.collection('chatRooms').get()).docs, hasLength(1));
    });
  });

  testWidgets('메시지를 길게 눌러 복사·답장하고 내가 보낸 답장을 삭제한다', (tester) async {
    final db = FakeFirebaseFirestore();
    final service = ChatService(firestore: db);
    final roomId = ChatService.inquiryId('item-1', 'requester');
    await db.collection('items').doc('item-1').set({
      'title': '검은 지갑',
      'authorId': 'owner',
      'authorNickname': '작성자',
      'status': 'OPEN',
    });
    await db.collection('users').doc('requester').set({'nickname': '문의자'});
    await service.send(
      roomId: roomId,
      userId: 'requester',
      inquiryItemId: 'item-1',
      input: '첫 문의예요.',
    );
    await service.send(roomId: roomId, userId: 'owner', input: '상대 원문입니다.');
    String? clipboardText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ChatRoomScreen(
          service: service,
          userId: 'requester',
          roomId: roomId,
          itemTitle: '검은 지갑',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('상대 원문입니다.'));
    await tester.pumpAndSettle();
    expect(find.text('복사'), findsNothing);
    final mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await mouse.down(tester.getCenter(find.text('상대 원문입니다.')));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      findsNWidgets(2),
    );
    expect(find.byType(PopupMenuDivider), findsOneWidget);
    expect(find.text('답장'), findsOneWidget);
    expect(find.text('삭제'), findsNothing);
    await tester.tap(find.text('복사'));
    await tester.pumpAndSettle();
    expect(clipboardText, '상대 원문입니다.');

    await mouse.down(tester.getCenter(find.text('첫 문의예요.')));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('삭제'), findsOneWidget);
    expect(find.text('답장'), findsNothing);
    await tester.tap(find.text('복사'));
    await tester.pumpAndSettle();
    expect(clipboardText, '첫 문의예요.');
    await mouse.removePointer();

    await tester.longPress(find.text('상대 원문입니다.'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      findsNWidgets(2),
    );
    expect(
      tester
          .getSize(
            find.byWidgetPredicate((widget) => widget is PopupMenuItem).first,
          )
          .width,
      lessThanOrEqualTo(200),
    );
    expect(find.text('삭제'), findsNothing);
    expect(find.text('답장'), findsOneWidget);
    await tester.tap(find.text('복사'));
    await tester.pumpAndSettle();
    expect(clipboardText, '상대 원문입니다.');

    await tester.longPress(find.text('상대 원문입니다.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('답장'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('답장 취소'), findsOneWidget);
    expect(find.text('작성자님에게 답장'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '답장 본문입니다.');
    await tester.pump();
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('답장 취소'), findsNothing);
    expect(find.text('상대 원문입니다.'), findsNWidgets(2));
    expect(find.text('작성자님에게 답장'), findsOneWidget);

    await tester.longPress(find.text('답장 본문입니다.'));
    await tester.pumpAndSettle();
    expect(find.text('복사'), findsOneWidget);
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('답장 본문입니다.'), findsNothing);
    expect(find.text(ChatService.deletedMessageText), findsOneWidget);
    expect(find.text('상대 원문입니다.'), findsOneWidget);
    await tester.longPress(find.text('상대 원문입니다.'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(8, 100));
    await tester.pumpAndSettle();
    expect(find.text('복사'), findsNothing);
  });

  test('이전 메시지는 기존 메시지와 함께 조회하고 순서를 유지한다', () async {
    final db = FakeFirebaseFirestore();
    final service = ChatService(firestore: db);
    final messages = db
        .collection('chatRooms')
        .doc('room')
        .collection('messages');
    for (var i = 0; i < 32; i++) {
      await messages.doc('m$i').set({
        'senderId': 'owner',
        'text': '메시지 $i',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(i),
      });
    }
    final recent = await service.watchMessages('room').first;
    expect(recent.hasMore, isTrue);
    expect(recent.messages, hasLength(30));
    expect(recent.messages.first.text, '메시지 31');
    final expanded = await service.watchMessages('room', limit: 60).first;
    expect(
      expanded.messages.take(30).map((message) => message.id),
      recent.messages.map((message) => message.id),
    );
    expect(expanded.messages.skip(30).map((message) => message.text), [
      '메시지 1',
      '메시지 0',
    ]);
    expect(expanded.hasMore, isFalse);
  });
}
