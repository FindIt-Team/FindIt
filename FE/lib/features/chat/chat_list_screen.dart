import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../../core/app_exception.dart';
import 'chat_service.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({
    super.key,
    required this.service,
    required this.userId,
    required this.onOpenRoom,
  });

  final ChatService service;
  final String userId;
  final ValueChanged<ChatRoom> onOpenRoom;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late Stream<List<ChatRoom>> _rooms = widget.service.watchRooms(widget.userId);
  late final Timer _clock;
  final _now = ValueNotifier(DateTime.now());
  static final _whitespace = RegExp(r'\s+');
  late final Future<SharedPreferences> _preferences =
      SharedPreferences.getInstance();
  final _hiddenThrough = <String, int>{};
  bool _loadingHiddenRooms = true;
  String get _hiddenRoomPrefix => 'findit.chat.hidden.${widget.userId}:';

  @override
  void initState() {
    super.initState();
    _loadHiddenRooms();
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _now.value = DateTime.now(),
    );
  }

  Future<void> _loadHiddenRooms() async {
    try {
      final preferences = await _preferences;
      if (!mounted) return;
      final prefix = _hiddenRoomPrefix;
      for (final key in preferences.getKeys().where(
        (key) => key.startsWith(prefix),
      )) {
        if (preferences.getInt(key) case final int timestamp) {
          _hiddenThrough[key.substring(prefix.length)] = timestamp;
        }
      }
    } catch (_) {
      // The conversation list remains usable if preferences are unavailable.
    } finally {
      if (mounted) setState(() => _loadingHiddenRooms = false);
    }
  }

  Future<bool> _confirmRemoval(ChatRoom room, int timestamp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('채팅방을 삭제할까요?'),
        content: const Text('이 기기의 내 목록에서 숨겨져요. 새 메시지가 오면 다시 표시돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return false;
    try {
      final preferences = await _preferences;
      if (await preferences.setInt('$_hiddenRoomPrefix${room.id}', timestamp)) {
        return true;
      }
    } catch (_) {
      // Keep the conversation visible if this device could not save the change.
    }
    if (mounted) {
      showAppNotice(ScaffoldMessenger.of(context), '채팅방을 목록에서 숨기지 못했어요.');
    }
    return false;
  }

  @override
  void dispose() {
    _clock.cancel();
    _now.dispose();
    super.dispose();
  }

  String _relativeTime(DateTime sentAt, DateTime now) {
    final elapsed = now.difference(sentAt);
    if (elapsed.inMinutes < 1) return '방금 전';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}분 전';
    if (elapsed.inDays < 1) return '${elapsed.inHours}시간 전';
    return '${elapsed.inDays}일 전';
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: StreamBuilder<List<ChatRoom>>(
      stream: _rooms,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppException.from(snapshot.error!).message),
                TextButton(
                  onPressed: () => setState(() {
                    _rooms = widget.service.watchRooms(widget.userId);
                  }),
                  child: const Text('다시 시도'),
                ),
              ],
            ),
          );
        }
        final loadedRooms = snapshot.data;
        if (loadedRooms == null || _loadingHiddenRooms) {
          return const Center(child: CircularProgressIndicator());
        }
        final rooms = loadedRooms.where((room) {
          final hiddenThrough = _hiddenThrough[room.id];
          return hiddenThrough == null ||
              (room.lastMessageAt?.microsecondsSinceEpoch ?? 0) > hiddenThrough;
        }).toList();
        if (rooms.isEmpty) {
          return const Center(child: Text('아직 대화가 없어요.'));
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: rooms.length,
          separatorBuilder: (_, _) => const Divider(
            height: 1,
            thickness: 1,
            indent: 84,
            endIndent: 24,
            color: AppTheme.border,
          ),
          itemBuilder: (context, index) {
            final room = rooms[index];
            final timestamp = room.lastMessageAt?.microsecondsSinceEpoch ?? 0;
            return Dismissible(
              key: ValueKey((room.id, timestamp)),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 24),
                color: Theme.of(context).colorScheme.error,
                child: const Text('삭제', style: TextStyle(color: Colors.white)),
              ),
              confirmDismiss: (_) => _confirmRemoval(room, timestamp),
              onDismissed: (_) =>
                  setState(() => _hiddenThrough[room.id] = timestamp),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 6,
                ),
                leading: const CircleAvatar(
                  radius: 22,
                  backgroundColor: AppTheme.surface,
                  child: DesignIcon('profile_user'),
                ),
                title: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        room.otherNickname(widget.userId),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (room.lastMessageAt case final sentAt?) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: ValueListenableBuilder(
                          valueListenable: _now,
                          builder: (context, now, _) => Text(
                            _relativeTime(sentAt, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  room.lastMessage.replaceAll(_whitespace, ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => widget.onOpenRoom(room),
              ),
            );
          },
        );
      },
    ),
  );
}
