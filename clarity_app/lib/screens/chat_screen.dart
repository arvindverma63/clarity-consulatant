import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../constants.dart';
import '../models/chat_models.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import 'chat_avatar.dart';

/// One conversation. Polls our server every few seconds while open;
/// an FCM push for this conversation triggers an immediate refresh.
/// Supports photos, delete for me / for everyone (time-limited) and blocking.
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

  String? _serverTime;
  bool _blockedByMe = false;
  bool _canSend = true;
  Duration _deleteWindow = const Duration(hours: 60);
  String _requestStatus = 'accepted';
  bool _isRequester = false;
  bool _responding = false;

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

  void _applyPageMeta(ChatPage page) {
    _serverTime = page.serverTime ?? _serverTime;
    _blockedByMe = page.blockedByMe;
    _canSend = page.canSend;
    _requestStatus = page.requestStatus;
    _isRequester = page.isRequester;
    if (page.deleteWindow > Duration.zero) _deleteWindow = page.deleteWindow;
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    final page = await _chat.messages(widget.conversationId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = page == null;
      if (page != null) {
        _messages
          ..clear()
          ..addAll(page.messages);
        _hasMore = page.hasMore;
        _applyPageMeta(page);
      }
    });
    _startTimer();
  }

  Future<void> _poll() async {
    if (_polling || _loading) return;
    _polling = true;
    try {
      final page = await _chat.messages(widget.conversationId, afterId: _lastServerId ?? 0, since: _serverTime);
      if (!mounted || page == null) return;
      setState(() {
        final known = _messages.map((m) => m.id).toSet();
        _messages.addAll(page.messages.where((m) => !known.contains(m.id)));
        for (final id in page.deletedIds) {
          final i = _messages.indexWhere((m) => m.id == id);
          if (i >= 0 && !_messages[i].deleted) _messages[i] = _messages[i].asDeleted();
        }
        _applyPageMeta(page);
      });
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
    final page = await _chat.messages(widget.conversationId, beforeId: oldest.id);
    if (!mounted) return;
    setState(() {
      _loadingOlder = false;
      if (page != null) {
        _messages.insertAll(0, page.messages);
        _hasMore = page.hasMore;
      }
    });
  }

  void _toast(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppConstants.callHangup : null));
  }

  // ---------------------------------------------------------------------------
  // Sending
  // ---------------------------------------------------------------------------

  Future<void> _send({ChatMessage? retry, String? imagePath, String? imageBase64}) async {
    final text = retry?.body ?? _input.text.trim();
    final b64 = retry?.pendingImageBase64 ?? imageBase64;
    if (text.isEmpty && b64 == null) return;

    final pending = retry?.copyWith(status: ChatMessageStatus.sending) ??
        ChatMessage(
          id: _tempId--,
          conversationId: widget.conversationId,
          senderId: _myId,
          body: text,
          createdAt: DateTime.now(),
          status: ChatMessageStatus.sending,
          localImagePath: imagePath,
          pendingImageBase64: b64,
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

    final (saved, error) = await _chat.send(widget.conversationId, text, imageBase64: b64);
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
    if (saved != null) {
      if (_requestStatus == 'none') {
        setState(() {
          _requestStatus = 'pending';
          _isRequester = true;
          _canSend = false;
        });
      }
      _poll();
    }
    if (saved == null && error != null && !error.startsWith('Network')) {
      _toast(error, error: true);
      if (error.contains('blocked') || error.contains('prohibited') || error.contains('violation')) {
        _showViolationWarningDialog(error);
      }
      _poll(); // pick up a block that happened meanwhile
    }
  }

  void _showViolationWarningDialog(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
        ),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 26),
            SizedBox(width: 8),
            Text('Content Warning', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          message.replaceAll('⚠️ ', ''),
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('I Understand', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _respondRequest(bool accept) async {
    setState(() => _responding = true);
    final (ok, err) = await _chat.respondRequest(widget.conversationId, accept: accept);
    if (!mounted) return;
    setState(() => _responding = false);
    if (ok) {
      _toast(accept ? 'Chat request accepted' : 'Chat request declined');
      setState(() {
        _requestStatus = accept ? 'accepted' : 'declined';
        _canSend = accept;
      });
      _poll();
    } else {
      _toast(err ?? 'Could not respond to request', error: true);
    }
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: source, imageQuality: 75, maxWidth: 1600, maxHeight: 1600);
    } catch (e) {
      _toast('Could not open ${source == ImageSource.camera ? 'the camera' : 'your photos'}.', error: true);
      return;
    }
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 8 * 1024 * 1024) {
      _toast('That photo is too large (max 8 MB).', error: true);
      return;
    }
    await _send(imagePath: picked.path, imageBase64: base64Encode(bytes));
  }

  // ---------------------------------------------------------------------------
  // Delete / block
  // ---------------------------------------------------------------------------

  bool _canDeleteForEveryone(ChatMessage m) =>
      m.senderId == _myId && m.id > 0 && !m.deleted && DateTime.now().difference(m.createdAt) < _deleteWindow;

  Future<void> _onLongPress(ChatMessage m) async {
    HapticFeedback.selectionClick();
    final mine = m.senderId == _myId;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.body.isNotEmpty && !m.deleted)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy text'),
                onTap: () => Navigator.pop(ctx, 'copy'),
              ),
            if (m.id < 0)
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Remove'),
                onTap: () => Navigator.pop(ctx, 'remove'),
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete for me'),
                onTap: () => Navigator.pop(ctx, 'me'),
              ),
              if (_canDeleteForEveryone(m))
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined, color: AppConstants.callHangup),
                  title: const Text('Delete for everyone', style: TextStyle(color: AppConstants.callHangup)),
                  onTap: () => Navigator.pop(ctx, 'everyone'),
                )
              else if (mine && !m.deleted)
                ListTile(
                  enabled: false,
                  leading: const Icon(Icons.delete_forever_outlined),
                  title: const Text('Delete for everyone'),
                  subtitle: Text('Only available for ${_windowLabel()} after sending'),
                ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body));
        _toast('Copied');
      case 'remove':
        setState(() => _messages.removeWhere((x) => x.id == m.id));
      case 'me':
        final ok = await _confirm('Delete message?', 'It will be removed from this chat on your phone only.', 'Delete for me');
        if (!ok) return;
        final error = await _chat.deleteMessage(m.id, everyone: false);
        if (error != null) return _toast(error, error: true);
        setState(() => _messages.removeWhere((x) => x.id == m.id));
      case 'everyone':
        final ok = await _confirm(
          'Delete for everyone?',
          'This message will be replaced with "This message was deleted" for you and ${widget.peer.name}.',
          'Delete for everyone',
        );
        if (!ok) return;
        final error = await _chat.deleteMessage(m.id, everyone: true);
        if (error != null) return _toast(error, error: true);
        setState(() {
          final i = _messages.indexWhere((x) => x.id == m.id);
          if (i >= 0) _messages[i] = _messages[i].asDeleted();
        });
    }
  }

  String _windowLabel() {
    final h = _deleteWindow.inHours;
    if (h >= 48) return '${(h / 24).toStringAsFixed(h % 24 == 0 ? 0 : 1)} days';
    if (h >= 1) return '$h hours';
    return '${_deleteWindow.inMinutes} minutes';
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _setBlocked(bool block) async {
    if (block) {
      final ok = await _confirm(
        'Block ${widget.peer.name}?',
        'They won\'t be able to message or call you. They won\'t be told you blocked them.',
        'Block',
      );
      if (!ok) return;
    }
    final error = await _chat.setBlocked(widget.conversationId, block);
    if (error != null) return _toast(error, error: true);
    setState(() {
      _blockedByMe = block;
      if (!block) _canSend = true;
    });
    _toast(block ? '${widget.peer.name} is blocked' : '${widget.peer.name} is unblocked');
    _poll();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final peer = widget.peer;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(name: peer.name, url: peer.avatar, size: 38, online: peer.isOnline && !_blockedByMe),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(peer.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(
                    _blockedByMe
                        ? 'Blocked'
                        : peer.isOnline
                            ? 'Online'
                            : (peer.title?.isNotEmpty == true ? peer.title! : ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: !_blockedByMe && peer.isOnline ? AppConstants.callOnline : AppConstants.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) => _setBlocked(v == 'block'),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _blockedByMe ? 'unblock' : 'block',
                child: Row(
                  children: [
                    Icon(_blockedByMe ? Icons.lock_open_rounded : Icons.block_rounded,
                        size: 20, color: _blockedByMe ? null : AppConstants.callHangup),
                    const SizedBox(width: 12),
                    Text(_blockedByMe ? 'Unblock' : 'Block',
                        style: TextStyle(color: _blockedByMe ? null : AppConstants.callHangup)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          if (_blockedByMe)
            _InfoBar(
              text: 'You blocked ${peer.name}.',
              action: TextButton(onPressed: () => _setBlocked(false), child: const Text('Unblock')),
            )
          else if (_requestStatus == 'declined')
            const _InfoBar(text: 'This chat request was declined.')
          else if (_requestStatus == 'pending')
            if (_isRequester)
              _PendingRequesterBar(peerName: peer.name)
            else
              _RequestActionBar(
                peerName: peer.name,
                loading: _responding,
                onAccept: () => _respondRequest(true),
                onDecline: () => _respondRequest(false),
              )
          else if (!_canSend)
            const _InfoBar(text: 'You can\'t send messages to this chat.')
          else ...[
            if (_requestStatus == 'none' && _messages.isEmpty)
              _RequestHintBar(peerName: peer.name),
            _Composer(
              controller: _input,
              onSend: () => _send(),
              onAttach: _pickPhoto,
              hintText: _requestStatus == 'none' ? 'Type a request message...' : 'Message',
            ),
          ],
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
      final isNone = _requestStatus == 'none';
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(isNone ? Icons.send_rounded : Icons.chat_bubble_outline_rounded,
                  size: 40, color: AppConstants.primary),
              const SizedBox(height: 12),
              Text(
                isNone ? 'Start a chat request' : 'Say hello to ${widget.peer.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                isNone
                    ? 'Send 1 message to request a conversation with ${widget.peer.name}. Once accepted, you can chat freely.'
                    : 'Messages are private between the two of you.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppConstants.textSecondary, height: 1.3),
              ),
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
      final groupedWithNext =
          next != null && next.senderId == m.senderId && next.createdAt.difference(m.createdAt).inMinutes < 3;
      out.add(_Bubble(
        key: ValueKey(m.id),
        message: m,
        mine: m.senderId == _myId,
        showTime: !groupedWithNext,
        onRetry: m.status == ChatMessageStatus.failed ? () => _send(retry: m) : null,
        onLongPress: () => _onLongPress(m),
        onOpenImage: m.imageUrl != null ? () => _openImage(m.imageUrl!) : null,
      ));
    }
    return out;
  }

  void _openImage(String url) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _ImageViewer(url: url)));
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
  final VoidCallback onLongPress;
  final VoidCallback? onOpenImage;

  const _Bubble({
    super.key,
    required this.message,
    required this.mine,
    required this.showTime,
    required this.onLongPress,
    this.onRetry,
    this.onOpenImage,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width * 0.75;
    final m = message;
    final failed = m.status == ChatMessageStatus.failed;
    final textColor = mine ? Colors.white : AppConstants.textPrimary;

    Widget content;
    if (m.deleted) {
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block_rounded, size: 15, color: mine ? Colors.white70 : AppConstants.textMuted),
            const SizedBox(width: 6),
            Text(
              mine ? 'You deleted this message' : 'This message was deleted',
              style: TextStyle(
                fontSize: 14,
                fontStyle: FontStyle.italic,
                color: mine ? Colors.white70 : AppConstants.textSecondary,
              ),
            ),
          ],
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.hasImage)
            Padding(
              padding: const EdgeInsets.all(4),
              child: _ChatImage(message: m, maxWidth: maxWidth - 8, onTap: onOpenImage),
            ),
          if (m.body.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(14, m.hasImage ? 4 : 10, 14, 10),
              child: Text(m.body, style: TextStyle(fontSize: 15, height: 1.35, color: textColor)),
            ),
        ],
      );
    }

    Widget status = const SizedBox.shrink();
    if (mine && !m.deleted) {
      status = switch (m.status) {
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
            onLongPress: onLongPress,
            child: Container(
              constraints: BoxConstraints(maxWidth: maxWidth),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: m.deleted
                    ? (mine ? AppConstants.primary.withValues(alpha: 0.75) : Colors.white)
                    : (mine ? AppConstants.primary : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
                border: mine ? null : Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: content,
            ),
          ),
          if (showTime || failed)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    failed
                        ? 'Not sent · Tap to retry'
                        : m.status == ChatMessageStatus.sending && m.hasImage
                            ? 'Sending photo…'
                            : DateFormat.jm().format(m.createdAt),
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

/// Photo inside a bubble: local file while uploading, network image once sent.
class _ChatImage extends StatelessWidget {
  final ChatMessage message;
  final double maxWidth;
  final VoidCallback? onTap;

  const _ChatImage({required this.message, required this.maxWidth, this.onTap});

  @override
  Widget build(BuildContext context) {
    final w = message.imageWidth ?? 4;
    final h = message.imageHeight ?? 3;
    final ratio = (w / h).clamp(0.6, 1.8);
    final width = maxWidth.clamp(120.0, 260.0);
    final sending = message.status == ChatMessageStatus.sending;

    final Widget image = message.localImagePath != null && message.imageUrl == null
        ? Image.file(File(message.localImagePath!), fit: BoxFit.cover)
        : CachedNetworkImage(
            imageUrl: message.imageUrl!,
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: const Color(0xFFEEF1F4)),
            errorWidget: (_, _, _) => Container(
              color: const Color(0xFFEEF1F4),
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined, color: AppConstants.textMuted),
            ),
          );

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: width,
          height: width / ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              if (sending)
                Container(
                  color: Colors.black26,
                  alignment: Alignment.center,
                  child: const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  final String url;
  const _ImageViewer({required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: const Border(),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _InfoBar extends StatelessWidget {
  final String text;
  final Widget? action;
  const _InfoBar({required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEF1F4))),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(child: Text(text, style: const TextStyle(color: AppConstants.textSecondary))),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final String hintText;

  const _Composer({
    required this.controller,
    required this.onSend,
    required this.onAttach,
    this.hintText = 'Message',
  });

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
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              onPressed: widget.onAttach,
              tooltip: 'Send photo',
              icon: const Icon(Icons.add_photo_alternate_outlined, color: AppConstants.textSecondary),
            ),
            Expanded(
              child: TextField(
                controller: widget.controller,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: widget.hintText,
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

class _PendingRequesterBar extends StatelessWidget {
  final String peerName;
  const _PendingRequesterBar({required this.peerName});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        border: Border(top: BorderSide(color: Colors.amber.shade200)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Icon(Icons.hourglass_top_rounded, color: Colors.amber.shade800, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Request pending · You can send more messages once $peerName accepts your request.',
                style: TextStyle(fontSize: 13, color: Colors.amber.shade900, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestActionBar extends StatelessWidget {
  final String peerName;
  final bool loading;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _RequestActionBar({
    required this.peerName,
    required this.loading,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.mail_outline_rounded, size: 20, color: AppConstants.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$peerName sent you a chat request',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Accept this request to continue chatting, or decline to dismiss.',
              style: TextStyle(fontSize: 12, color: AppConstants.textSecondary),
            ),
            const SizedBox(height: 12),
            if (loading)
              const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)))
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppConstants.callHangup,
                        side: const BorderSide(color: AppConstants.callHangup, width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: onDecline,
                      child: const Text('Decline', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: onAccept,
                      child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _RequestHintBar extends StatelessWidget {
  final String peerName;
  const _RequestHintBar({required this.peerName});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.blue.shade50,
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: Colors.blue.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Send 1 message to start a chat request with $peerName.',
              style: TextStyle(fontSize: 12, color: Colors.blue.shade800),
            ),
          ),
        ],
      ),
    );
  }
}
