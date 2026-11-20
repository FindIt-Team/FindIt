import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/app_exception.dart';

class ChatRoom {
  ChatRoom._(DocumentSnapshot<Map<String, dynamic>> snapshot)
    : id = snapshot.id,
      itemTitle = snapshot['itemTitle'] as String,
      authorId = snapshot['authorId'] as String,
      authorNickname = snapshot['authorNickname'] as String,
      requesterNickname = snapshot['requesterNickname'] as String,
      lastMessage = snapshot['lastMessage'] as String,
      lastMessageAt = (snapshot['updatedAt'] as Timestamp?)?.toDate();

  final String id;
  final String itemTitle;
  final String authorId;
  final String authorNickname;
  final String requesterNickname;
  final String lastMessage;
  final DateTime? lastMessageAt;

  String otherNickname(String userId) =>
      userId == authorId ? requesterNickname : authorNickname;
}

class ChatMessage {
  ChatMessage._(this.id, Map<String, dynamic> data)
    : senderId = data['senderId'] as String,
      text = data['text'] as String,
      createdAt = (data['createdAt'] as Timestamp?)?.toDate(),
      replyToId = data['replyToId'] as String?,
      isDeleted = data['deletedAt'] is Timestamp;

  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;
  final String? replyToId;
  final bool isDeleted;
}

class ChatMessagePage {
  ChatMessagePage._(QuerySnapshot<Map<String, dynamic>> snapshot, int pageSize)
    : messages = snapshot.docs
          .map((doc) => ChatMessage._(doc.id, doc.data()))
          .toList(growable: false),
      hasMore = snapshot.docs.length == pageSize;

  final List<ChatMessage> messages;
  final bool hasMore;
}

class ChatService {
  ChatService({FirebaseFirestore? firestore}) : _firestore = firestore;

  static const messageMaxLength = 1000;
  static const messagePageSize = 30;
  static const deletedMessageText = '삭제된 메시지입니다.';
  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('chatRooms');

  static String inquiryId(String itemId, String requesterId) =>
      '$itemId:$requesterId';

  Stream<List<ChatRoom>> watchRooms(String userId) async* {
    yield* _rooms
        .where('participantIds', arrayContains: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ChatRoom._).toList());
  }

  Stream<ChatRoom?> watchRoom(String roomId) async* {
    yield* _rooms
        .doc(roomId)
        .snapshots(includeMetadataChanges: true)
        // A cached miss is not evidence that the room has never been created.
        .where(
          (snapshot) =>
              !snapshot.metadata.hasPendingWrites &&
              (snapshot.exists || !snapshot.metadata.isFromCache),
        )
        .map((snapshot) => snapshot.exists ? ChatRoom._(snapshot) : null);
  }

  Stream<ChatMessagePage> watchMessages(
    String roomId, {
    int limit = messagePageSize,
  }) => _rooms
      .doc(roomId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .where((snapshot) => !snapshot.metadata.hasPendingWrites)
      .map((snapshot) => ChatMessagePage._(snapshot, limit));

  Stream<ChatMessage?> watchMessage(String roomId, String messageId) => _rooms
      .doc(roomId)
      .collection('messages')
      .doc(messageId)
      .snapshots()
      .map((doc) {
        final data = doc.data();
        return data == null ? null : ChatMessage._(doc.id, data);
      });

  Future<void> send({
    required String roomId,
    required String userId,
    required String input,
    String? inquiryItemId,
    String? replyToId,
  }) async {
    final body = input.trim();
    if (body.isEmpty || body.runes.length > messageMaxLength) {
      throw const AppException(
        AppErrorCode.validation,
        '메시지를 1~1000자로 입력해 주세요.',
      );
    }

    final room = _rooms.doc(roomId);
    final message = room.collection('messages').doc();
    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(room);
      if (replyToId != null) {
        final target = await transaction.get(
          room.collection('messages').doc(replyToId),
        );
        final data = target.data();
        if (data == null ||
            data['deletedAt'] != null ||
            data['senderId'] == userId) {
          throw const AppException(AppErrorCode.conflict, '답장할 수 없는 메시지예요.');
        }
      }
      final summary = {
        'lastMessageId': message.id,
        'lastMessage': body,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (existing.exists) {
        transaction.update(room, summary);
      } else {
        if (inquiryItemId == null ||
            roomId != inquiryId(inquiryItemId, userId)) {
          throw const AppException(AppErrorCode.validation, '대화방을 찾을 수 없어요.');
        }
        final item = await transaction.get(
          _db.collection('items').doc(inquiryItemId),
        );
        if (!item.exists || item['status'] != 'OPEN') {
          throw const AppException(
            AppErrorCode.conflict,
            '현재 문의할 수 없는 게시글이에요.',
          );
        }
        final profile = await transaction.get(
          _db.collection('users').doc(userId),
        );
        final authorId = item['authorId'] as String;
        transaction.set(room, {
          ...summary,
          'itemId': inquiryItemId,
          'itemTitle': item['title'],
          'authorId': authorId,
          'authorNickname': item['authorNickname'],
          'requesterId': userId,
          'requesterNickname': profile['nickname'],
          'participantIds': [authorId, userId],
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      transaction.set(message, {
        'senderId': userId,
        'text': body,
        'createdAt': FieldValue.serverTimestamp(),
        'replyToId': ?replyToId,
      });
    });
  }

  Future<void> deleteMessage({
    required String roomId,
    required String messageId,
    required String userId,
  }) async {
    final room = _rooms.doc(roomId);
    final message = room.collection('messages').doc(messageId);
    await _db.runTransaction((transaction) async {
      final currentRoom = await transaction.get(room);
      final current = (await transaction.get(message)).data();
      if (current == null || current['senderId'] != userId) {
        throw const AppException(
          AppErrorCode.validation,
          '내가 보낸 메시지만 삭제할 수 있어요.',
        );
      }
      if (current['deletedAt'] != null) return;
      transaction.update(message, {
        'text': deletedMessageText,
        'deletedAt': FieldValue.serverTimestamp(),
        'replyToId': FieldValue.delete(),
      });
      if (currentRoom['lastMessageId'] == messageId) {
        transaction.update(room, {'lastMessage': deletedMessageText});
      }
    });
  }
}
