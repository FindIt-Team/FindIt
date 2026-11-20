import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../../core/app_exception.dart';
import '../../core/async_action.dart';
import 'chat_service.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.service,
    required this.userId,
    required this.roomId,
    required this.itemTitle,
    this.inquiryItemId,
  });

  final ChatService service;
  final String userId;
  final String roomId;
  final String itemTitle;
  final String? inquiryItemId;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  late Stream<ChatRoom?> _room = widget.service.watchRoom(widget.roomId);
  final _draft = TextEditingController();
  final _draftFocus = FocusNode();
  final _scroll = ScrollController();
  final _sendAction = AsyncAction();
  String? _replyToId;

  Future<void> _send() async {
    if (_draft.text.trim().isEmpty) return;
    final sent = await _sendAction.run(
      () => widget.service.send(
        roomId: widget.roomId,
        userId: widget.userId,
        input: _draft.text,
        inquiryItemId: widget.inquiryItemId,
        replyToId: _replyToId,
      ),
    );
    if (!mounted || !sent) return;
    _draft.clear();
    setState(() => _replyToId = null);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _showMessageActions(ChatMessage message, Offset position) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final mine = message.senderId == widget.userId;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final localPosition = overlay.globalToLocal(position);
    final action = await showMenu<_MessageAction>(
      context: context,
      constraints: const BoxConstraints.tightFor(width: 128),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.border),
      ),
      position: RelativeRect.fromRect(
        Rect.fromLTWH(localPosition.dx, localPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: 12),
          value: _MessageAction.copy,
          child: Center(
            child: Text(
              '복사',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
            ),
          ),
        ),
        const PopupMenuDivider(height: 1, indent: 12, endIndent: 12),
        PopupMenuItem(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          value: mine ? _MessageAction.delete : _MessageAction.reply,
          child: Center(
            child: Text(
              mine ? '삭제' : '답장',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: mine
                    ? Theme.of(context).colorScheme.error
                    : AppTheme.ink,
              ),
            ),
          ),
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) {
          showAppNotice(ScaffoldMessenger.of(context), '메시지를 복사했어요.');
        }
      case _MessageAction.reply:
        if (_sendAction.isBusy) return;
        setState(() => _replyToId = message.id);
        _draftFocus.requestFocus();
      case _MessageAction.delete:
        await _confirmDelete(message);
      case null:
        break;
    }
  }

  Future<void> _confirmDelete(ChatMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('메시지를 삭제할까요?'),
        content: const Text('삭제하면 상대방도 메시지 내용을 볼 수 없어요.'),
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
    if (!mounted || confirmed != true) return;
    try {
      await widget.service.deleteMessage(
        roomId: widget.roomId,
        messageId: message.id,
        userId: widget.userId,
      );
    } catch (error) {
      if (mounted) {
        showAppNotice(
          ScaffoldMessenger.of(context),
          AppException.from(error).message,
        );
      }
    }
  }

  @override
  void dispose() {
    _sendAction.dispose();
    _draft.dispose();
    _draftFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<ChatRoom?>(
    stream: _room,
    builder: (context, snapshot) {
      final room = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leading: const DesignBackButton(),
          title: Text(room?.otherNickname(widget.userId) ?? '게시글 문의'),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: AppTheme.surface,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Text(
                    room?.itemTitle ?? widget.itemTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (snapshot.hasError)
                Expanded(
                  child: _ChatLoadError(
                    error: snapshot.error!,
                    onRetry: () => setState(() {
                      _room = widget.service.watchRoom(widget.roomId);
                    }),
                  ),
                )
              else if (snapshot.connectionState == ConnectionState.waiting)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                Expanded(
                  child: room == null
                      ? const Center(child: Text('작성자에게 첫 메시지를 보내 보세요.'))
                      : _ChatMessages(
                          service: widget.service,
                          roomId: widget.roomId,
                          userId: widget.userId,
                          otherNickname: room.otherNickname(widget.userId),
                          scroll: _scroll,
                          onMessageActions: _showMessageActions,
                        ),
                ),
                _buildComposer(room?.otherNickname(widget.userId) ?? '상대방'),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _buildComposer(String otherNickname) => ListenableBuilder(
    listenable: _sendAction,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_replyToId case final replyId?)
            Row(
              children: [
                Expanded(
                  child: _RemoteReplyPreview(
                    key: ValueKey(replyId),
                    service: widget.service,
                    roomId: widget.roomId,
                    messageId: replyId,
                    userId: widget.userId,
                    otherNickname: otherNickname,
                    composer: true,
                  ),
                ),
                IconButton(
                  tooltip: '답장 취소',
                  onPressed: _sendAction.isBusy
                      ? null
                      : () => setState(() => _replyToId = null),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          if (_sendAction.error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error.message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _draft,
                  focusNode: _draftFocus,
                  readOnly: _sendAction.isBusy,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: '메시지를 입력해 주세요'),
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                ),
              ),
              const SizedBox(width: 8),
              TextFieldTapRegion(
                child: ValueListenableBuilder(
                  valueListenable: _draft,
                  builder: (context, value, _) => IconButton(
                    tooltip: '메시지 보내기',
                    color: AppTheme.ink,
                    onPressed: _sendAction.isBusy || value.text.trim().isEmpty
                        ? null
                        : _send,
                    icon: _sendAction.isBusy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

enum _MessageAction { delete, copy, reply }

class _ChatMessages extends StatefulWidget {
  const _ChatMessages({
    required this.service,
    required this.roomId,
    required this.userId,
    required this.scroll,
    required this.otherNickname,
    required this.onMessageActions,
  });

  final ChatService service;
  final String roomId;
  final String userId;
  final String otherNickname;
  final ScrollController scroll;
  final void Function(ChatMessage, Offset) onMessageActions;

  @override
  State<_ChatMessages> createState() => _ChatMessagesState();
}

class _ChatMessagesState extends State<_ChatMessages> {
  StreamSubscription<ChatMessagePage>? _subscription;
  ChatMessagePage? _page;
  Map<String, int> _messageIndices = const {};
  int _limit = ChatService.messagePageSize;
  bool _loading = true;
  Object? _streamError;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _subscription?.cancel();
    // Keep the loaded history subscribed so deletions update on both devices.
    _subscription = widget.service
        .watchMessages(widget.roomId, limit: _limit)
        .listen(
          (page) => setState(() {
            _page = page;
            final messages = page.messages;
            _messageIndices = {
              for (var i = 0; i < messages.length; i++) messages[i].id: i,
            };
            _loading = false;
            _streamError = null;
          }),
          onError: (Object error) => setState(() => _streamError = error),
        );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_streamError case final error?) {
      return _ChatLoadError(
        error: error,
        onRetry: () => setState(() {
          _streamError = null;
          _loading = true;
          _listen();
        }),
      );
    }
    final page = _page;
    if (page == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final messages = page.messages;
    if (messages.isEmpty) {
      return const Center(child: Text('아직 메시지가 없어요.'));
    }
    final showLoadOlder = page.hasMore || _loading;
    final messageIndices = _messageIndices;
    return ListView.builder(
      controller: widget.scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: messages.length + (showLoadOlder ? 1 : 0),
      findChildIndexCallback: (key) =>
          key is ValueKey<String> ? messageIndices[key.value] : null,
      itemBuilder: (context, index) {
        if (index < messages.length) {
          final message = messages[index];
          final newer = index == 0 ? null : messages[index - 1];
          final older = index + 1 < messages.length
              ? messages[index + 1]
              : null;
          final sentAt = message.createdAt?.toLocal();
          final olderAt = older?.createdAt?.toLocal();
          final showDay =
              sentAt != null &&
              (olderAt == null || !DateUtils.isSameDay(sentAt, olderAt));
          final replyToId = message.replyToId;
          final replyIndex = messageIndices[replyToId];
          final replyTarget = replyIndex == null ? null : messages[replyIndex];
          return _MessageBubble(
            key: ValueKey(message.id),
            message: message,
            mine: message.senderId == widget.userId,
            otherNickname: widget.otherNickname,
            showProfile:
                message.senderId != widget.userId &&
                !_isSameMessageGroup(message, older),
            day: showDay ? sentAt : null,
            time: sentAt != null && !_isSameMessageGroup(message, newer)
                ? _koreanTime(sentAt)
                : null,
            onLongPressStart: message.isDeleted
                ? null
                : (details) =>
                      widget.onMessageActions(message, details.globalPosition),
            onSecondaryTapUp: message.isDeleted
                ? null
                : (details) =>
                      widget.onMessageActions(message, details.globalPosition),
            reply: replyToId == null
                ? null
                : replyTarget != null
                ? _ReplyPreview(
                    text: replyTarget.text,
                    author: replyTarget.senderId == widget.userId
                        ? '나'
                        : widget.otherNickname,
                  )
                : _RemoteReplyPreview(
                    key: ValueKey(replyToId),
                    service: widget.service,
                    roomId: widget.roomId,
                    messageId: replyToId,
                    userId: widget.userId,
                    otherNickname: widget.otherNickname,
                  ),
          );
        }
        return Center(
          child: TextButton(
            onPressed: _loading
                ? null
                : () => setState(() {
                    _loading = true;
                    _limit += ChatService.messagePageSize;
                    _listen();
                  }),
            child: Text(_loading ? '불러오는 중…' : '이전 메시지 불러오기'),
          ),
        );
      },
    );
  }

  bool _isSameMessageGroup(ChatMessage message, ChatMessage? newer) {
    final sentAt = message.createdAt;
    final newerAt = newer?.createdAt;
    return newer?.senderId == message.senderId &&
        sentAt != null &&
        newerAt != null &&
        sentAt.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute ==
            newerAt.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
  }

  String _koreanTime(DateTime sentAt) {
    final time = TimeOfDay.fromDateTime(sentAt);
    final period = time.period == DayPeriod.am ? '오전' : '오후';
    final minute = time.minute.toString().padLeft(2, '0');
    return '$period ${time.hourOfPeriod}:$minute';
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.day,
    this.time,
    this.onLongPressStart,
    this.onSecondaryTapUp,
    this.reply,
    required this.otherNickname,
    required this.showProfile,
  });

  final ChatMessage message;
  final bool mine;
  final String otherNickname;
  final bool showProfile;
  final DateTime? day;
  final String? time;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureTapUpCallback? onSecondaryTapUp;
  final Widget? reply;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (day case final date?)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            '${date.year}년 ${date.month}월 ${date.day}일',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!mine)
                SizedBox(
                  width: 44,
                  child: showProfile
                      ? Padding(
                          padding: const EdgeInsets.only(top: 5, right: 8),
                          child: Semantics(
                            label: '$otherNickname 프로필',
                            child: const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppTheme.surface,
                              child: DesignIcon('profile_user', size: 22),
                            ),
                          ),
                        )
                      : null,
                ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: mine
                      ? constraints.maxWidth * 0.78
                      : (constraints.maxWidth - 44) * 0.88,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    textDirection: mine ? TextDirection.rtl : TextDirection.ltr,
                    children: [
                      Flexible(
                        child: Material(
                          color: mine ? AppTheme.brandSoft : AppTheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onLongPressStart: onLongPressStart,
                            onSecondaryTapUp: onSecondaryTapUp,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (reply case final quote?) ...[
                                    quote,
                                    const SizedBox(height: 6),
                                  ],
                                  Text(
                                    message.text,
                                    style: message.isDeleted
                                        ? Theme.of(context).textTheme.bodySmall
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (time case final label?)
                        Padding(
                          padding: EdgeInsets.only(
                            left: mine ? 0 : 6,
                            right: mine ? 6 : 0,
                          ),
                          child: Text(
                            label,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({
    required this.text,
    required this.author,
    this.composer = false,
  });

  final String text;
  final String author;
  final bool composer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: composer ? 8 : 0, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          author == '나' ? '나에게 답장' : '$author님에게 답장',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          text.replaceAll(RegExp(r'\s+'), ' '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _RemoteReplyPreview extends StatefulWidget {
  const _RemoteReplyPreview({
    super.key,
    required this.service,
    required this.roomId,
    required this.messageId,
    required this.userId,
    required this.otherNickname,
    this.composer = false,
  });

  final ChatService service;
  final String roomId;
  final String messageId;
  final String userId;
  final String otherNickname;
  final bool composer;

  @override
  State<_RemoteReplyPreview> createState() => _RemoteReplyPreviewState();
}

class _RemoteReplyPreviewState extends State<_RemoteReplyPreview> {
  late final _message = widget.service.watchMessage(
    widget.roomId,
    widget.messageId,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<ChatMessage?>(
    stream: _message,
    builder: (context, snapshot) => _ReplyPreview(
      author: snapshot.data?.senderId == widget.userId
          ? '나'
          : widget.otherNickname,
      composer: widget.composer,
      text:
          snapshot.data?.text ??
          (snapshot.connectionState == ConnectionState.waiting
              ? '원본 메시지 불러오는 중…'
              : '원본 메시지를 볼 수 없어요.'),
    ),
  );
}

class _ChatLoadError extends StatelessWidget {
  const _ChatLoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppException.from(error).message),
        TextButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    ),
  );
}
