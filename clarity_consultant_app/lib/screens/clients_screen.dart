import 'dart:async';
import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../widgets/notification_bell.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';

/// Clients the consultant can message. Chat only: no calls, and no phone numbers or emails.
class ClientsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ClientsScreen({super.key, this.onOpenDrawer});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  int _token = 0;

  List<UserModel>? _clients;
  bool _failed = false;

  /// Client whose chat is opening, to show a spinner on their button.
  int? _opening;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ++_token;
    final clients = await ApiService().getClients(search: _search.text.trim());
    if (!mounted || token != _token) return;
    setState(() {
      _failed = clients == null && _clients == null;
      if (clients != null) _clients = clients;
    });
    if (clients == null && _clients != null) _toast('Could not refresh the list.');
  }

  void _onSearch(String _) {
    setState(() {}); // show or hide the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppConstants.callHangup));
  }

  Future<void> _message(UserModel client) async {
    if (_opening != null) return;
    setState(() => _opening = client.id);
    final (conversation, error) = await ChatService().start(client.id);
    if (!mounted) return;
    setState(() => _opening = null);
    if (conversation == null) {
      _toast(error ?? 'Could not open the chat.');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(conversationId: conversation.id, peer: conversation.peer)),
    );
    ChatService().conversations(); // refresh the unread badge
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        leading: drawerButton(widget.onOpenDrawer),
        title: const Text('Clients'),
        actions: const [NotificationBell()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search clients by name',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _onSearch('');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: RefreshIndicator(onRefresh: _load, child: _body())),
        ],
      ),
    );
  }

  Widget _body() {
    final clients = _clients;
    Widget message(Widget child) => LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: box.maxHeight, child: child),
          ),
        );

    if (clients == null && !_failed) return const Center(child: CircularProgressIndicator());
    if (clients == null) {
      return message(EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load clients',
        message: 'Check your connection and try again.',
        action: OutlinedButton(onPressed: _load, child: const Text('Retry')),
      ));
    }
    if (clients.isEmpty) {
      return message(EmptyState(
        icon: Icons.people_outline_rounded,
        title: _search.text.trim().isEmpty ? 'No clients yet' : 'No clients found',
        message: _search.text.trim().isEmpty
            ? 'Clients who sign up to Ank Talks will appear here.'
            : 'Nobody matches "${_search.text.trim()}".',
      ));
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: clients.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
      itemBuilder: (context, i) {
        final c = clients[i];
        final name = c.name.trim().isEmpty ? 'Client' : c.name.trim();
        final opening = _opening == c.id;
        return Material(
          color: AppConstants.surface,
          child: ListTile(
            key: ValueKey(c.id),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: AppAvatar(name: name, url: c.avatar, size: 44, online: c.isOnline),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(c.isOnline ? 'Online' : 'Client'),
            onTap: () => _message(c),
            trailing: FilledButton.tonalIcon(
              onPressed: _opening == null ? () => _message(c) : null,
              icon: opening
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Message'),
            ),
          ),
        );
      },
    );
  }
}
