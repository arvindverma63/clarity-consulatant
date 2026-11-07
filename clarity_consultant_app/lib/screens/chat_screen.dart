import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants.dart';
import '../models/chat_models.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import 'chat_avatar.dart';

/// One conversation. Polls our server every few seconds while open;
/// an FCM push for this conversation triggers an immediate refresh.
class ChatScreen extends StatefulWidget {
  final int conversationId;
  final ChatPeer peer;

  const ChatScreen({super.key, required this.conversationId, required this.peer});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _pollEvery = Duration(seconds: 4);

  final _chat = ChatService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  final List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _loadFailed = false;
  bool _hasMore = false;
  bool _loadingOlder = false;
  bool _polling = false;
  int _tempId = -1;

  Timer? _timer;
  StreamSubscription<int>? _pushSub;

  int get _myId => ApiService().currentUser?.id ?? 0;
  int? get _lastServerId {
    for (final m in _messages.reversed) {
      if (m.id > 0) return m.id;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chat.activeConversationId = widget.conversationId;
    _pushSub = _chat.incoming.where((id) => id == widget.conversationId).listen((_) => _poll());
    _scroll.addListener(_onScroll);
    _loadInitial();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_chat.activeConversationId == widget.conversationId) _chat.activeConversationId = null;
    _timer?.cancel();
    _pushSub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop polling in the background; catch up when the app returns.
    if (state == AppLifecycleState.resumed) {
      _chat.activeConversationId = widget.conversationId;
      _poll();
      _startTimer();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      _chat.activeConversationId = null;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollEvery, (_) => _poll());
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    final res = await _chat.messages(widget.conversationId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = res == null;
      if (res != null) {
        _messages
          ..clear()
          ..addAll(res.messages);
        _hasMore = res.hasMore;
      }
    });
    _startTimer();
  }

  Future<void> _poll() async {
    if (_polling || _loading) return;
    _polling = true;
    try {
      final after = _lastServerId;
      final res = await _chat.messages(widget.conversationId, afterId: after ?? 0);
      if (!mounted || res == null || res.messages.isEmpty) return;
      final known = _messages.map((m) => m.id).toSet();
      final fresh = res.messages.where((m) => !known.contains(m.id)).toList();
      if (fresh.isNotEmpty) setState(() => _messages.addAll(fresh));
    } finally {
      _polling = false;
    }
  }

  void _onScroll() {
    // List is reversed: maxScrollExtent is the top (oldest messages).
    if (_hasMore && !_loadingOlder && _scroll.position.pixels > _scroll.position.maxScrollExtent - 200) {
      _loadOlder();
    }
  }

  Future<void> _loadOlder() async {
    final oldest = _messages.firstWhere((m) => m.id > 0, orElse: () => _messages.first);
    setState(() => _loadingOlder = true);
    final res = await _chat.messages(widget.conversationId, beforeId: oldest.id);
    if (!mounted) return;
    setState(() {
      _loadingOlder = false;
      if (res != null) {
        _messages.insertAll(0, res.messages);
        _hasMore = res.hasMore;
      }
    });
  }

  Future<void> _send([ChatMessage? retry]) async {
    final text = retry?.body ?? _input.text.trim();
    if (text.isEmpty) return;

    final pending = retry?.copyWith(status: ChatMessageStatus.sending) ??
        ChatMessage(
          id: _tempId--,
          conversationId: widget.conversationId,
          senderId: _myId,
          body: text,
          createdAt: DateTime.now(),
          status: ChatMessageStatus.sending,
        );

    setState(() {
      if (retry != null) {
        final i = _messages.indexWhere((m) => m.id == retry.id);
        if (i >= 0) _messages[i] = pending;
      } else {
        _messages.add(pending);
        _input.clear();
      }
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);

    final saved = await _chat.send(widget.conversationId, text);
    if (!mounted) return;
    setState(() {
      final i = _messages.indexWhere((m) => m.id == pending.id);
      if (i < 0) return;
      if (saved == null) {
        _messages[i] = pending.copyWith(status: ChatMessageStatus.failed);
      } else if (_messages.any((m) => m.id == saved.id)) {
        _messages.removeAt(i); // poll already delivered it
      } else {
        _messages[i] = saved;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final peer = widget.peer;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(name: peer.name, url: peer.avatar, size: 38, online: peer.isOnline),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(peer.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(
                    peer.isOnline ? 'Online' : (peer.title?.isNotEmpty == true ? peer.title! : ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: peer.isOnline ? AppConstants.callOnline : AppConstants.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          _Composer(controller: _input, onSend: () => _send()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: AppConstants.textMuted),
            const SizedBox(height: 12),
            const Text('Could not load messages'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _loadInitial, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chat_bubble_outline_rounded, size: 40, color: AppConstants.textMuted),
              const SizedBox(height: 12),
              Text('Say hello to ${widget.peer.name}',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('Messages are private between the two of you.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppConstants.textSecondary)),
            ],
          ),
        ),
      );
    }

    final items = _buildItems();
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: items.length + (_loadingOlder ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        return items[items.length - 1 - i];
      },
    );
  }

  /// Bubbles with date separators, oldest first (the list view reverses them).
  List<Widget> _buildItems() {
    final out = <Widget>[];
    DateTime? lastDay;
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      final day = DateTime(m.createdAt.year, m.createdAt.month, m.createdAt.day);
      if (lastDay == null || day != lastDay) {
        out.add(_DateChip(day: day));
        lastDay = day;
      }
      final next = i + 1 < _messages.length ? _messages[i + 1] : null;
      final groupedWithNext = next != null &&
          next.senderId == m.senderId &&
          next.createdAt.difference(m.createdAt).inMinutes < 3;
      out.add(_Bubble(
        message: m,
        mine: m.senderId == _myId,
        showTime: !groupedWithNext,
        onRetry: m.status == ChatMessageStatus.failed ? () => _send(m) : null,
      ));
    }
    return out;
  }
}

class _DateChip extends StatelessWidget {
  final DateTime day;
  const _DateChip({required this.day});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final label = day == today
        ? 'Today'
        : day == today.subtract(const Duration(days: 1))
            ? 'Yesterday'
            : DateFormat(day.year == now.year ? 'd MMMM' : 'd MMMM y').format(day);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary)),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  final bool showTime;
  final VoidCallback? onRetry;

  const _Bubble({required this.message, required this.mine, required this.showTime, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width * 0.78;
    final failed = message.status == ChatMessageStatus.failed;

    Widget status = const SizedBox.shrink();
    if (mine) {
      status = switch (message.status) {
        ChatMessageStatus.sending => const Icon(Icons.schedule_rounded, size: 13, color: AppConstants.textMuted),
        ChatMessageStatus.failed => const Icon(Icons.error_outline_rounded, size: 14, color: AppConstants.callHangup),
        ChatMessageStatus.sent => const Icon(Icons.check_rounded, size: 14, color: AppConstants.textMuted),
      };
    }

    return Padding(
      padding: EdgeInsets.only(bottom: showTime ? 10 : 3),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onRetry,
            child: Container(
              constraints: BoxConstraints(maxWidth: maxWidth),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: mine ? AppConstants.primary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
                border: mine ? null : Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SelectableText(
                message.body,
                style: TextStyle(fontSize: 15, height: 1.35, color: mine ? Colors.white : AppConstants.textPrimary),
              ),
            ),
          ),
          if (showTime || failed)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    failed ? 'Not sent · Tap to retry' : DateFormat.jm().format(message.createdAt),
                    style: TextStyle(fontSize: 11, color: failed ? AppConstants.callHangup : AppConstants.textMuted),
                  ),
                  if (mine && !failed) ...[const SizedBox(width: 4), status],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  const _Composer({required this.controller, required this.onSend});

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final has = widget.controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEF1F4))),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: widget.controller,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Message',
                  counterText: '',
                  filled: true,
                  fillColor: AppConstants.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _hasText ? widget.onSend : null,
              tooltip: 'Send',
              style: IconButton.styleFrom(
                backgroundColor: AppConstants.primary,
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                fixedSize: const Size(46, 46),
              ),
              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
