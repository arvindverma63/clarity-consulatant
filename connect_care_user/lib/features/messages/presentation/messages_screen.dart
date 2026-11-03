import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import 'chat_message.dart';
import 'chat_screen.dart';

class _Conversation {
  final String name;
  final String subtitle;
  final Color color;
  final String time;
  int unreadCount;
  List<ChatMessage> messages;

  _Conversation({
    required this.name,
    required this.subtitle,
    required this.color,
    required this.time,
    required this.unreadCount,
    required this.messages,
  });

  String get lastMessage =>
      messages.isEmpty ? 'Start a conversation' : messages.last.text;
}

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  late final List<_Conversation> _conversations = [
    _Conversation(
      name: 'Dr. Rahul Sharma',
      subtitle: 'General Physician',
      color: const Color(0xFF176B68),
      time: '10:30 AM',
      unreadCount: 2,
      messages: [
        const ChatMessage(
          text: 'Hello! How can I help you today?',
          time: '10:25 AM',
          isMe: false,
        ),
        const ChatMessage(
          text: 'I would like to discuss my appointment.',
          time: '10:28 AM',
          isMe: true,
        ),
        const ChatMessage(
          text: 'Sure. Please tell me what you need help with.',
          time: '10:30 AM',
          isMe: false,
        ),
      ],
    ),
    _Conversation(
      name: 'Neha Singh',
      subtitle: 'Counsellor',
      color: const Color(0xFF8B6BA8),
      time: 'Yesterday',
      unreadCount: 0,
      messages: [
        const ChatMessage(
          text: 'Your session details are ready.',
          time: 'Yesterday',
          isMe: false,
        ),
      ],
    ),
    _Conversation(
      name: 'Amit Kumar',
      subtitle: 'Career Guidance',
      color: const Color(0xFFB47B3C),
      time: 'Monday',
      unreadCount: 0,
      messages: [
        const ChatMessage(
          text: 'Thank you for connecting.',
          time: 'Monday',
          isMe: false,
        ),
      ],
    ),
  ];

  List<_Conversation> get _filteredConversations {
    final query = _searchQuery.trim().toLowerCase();

    if (query.isEmpty) return _conversations;

    return _conversations.where((conversation) {
      return conversation.name.toLowerCase().contains(query) ||
          conversation.subtitle.toLowerCase().contains(query) ||
          conversation.lastMessage.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openChat(_Conversation conversation) async {
    setState(() {
      conversation.unreadCount = 0;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversationName: conversation.name,
          subtitle: conversation.subtitle,
          avatarColor: conversation.color,
          initialMessages: List<ChatMessage>.from(conversation.messages),
          onMessagesUpdated: (messages) {
            conversation.messages = List<ChatMessage>.from(messages);

            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversations = _filteredConversations;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppTheme.backgroundColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Search conversations',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: conversations.isEmpty
                ? const Center(child: Text('No conversations found.'))
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: conversations.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 82),
                    itemBuilder: (context, index) {
                      final conversation = conversations[index];

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          radius: 27,
                          backgroundColor: conversation.color.withValues(
                            alpha: 0.12,
                          ),
                          child: Text(
                            conversation.name[0],
                            style: TextStyle(
                              color: conversation.color,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        title: Text(
                          conversation.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              conversation.subtitle,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              conversation.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              conversation.time,
                              style: const TextStyle(fontSize: 11),
                            ),
                            const SizedBox(height: 7),
                            if (conversation.unreadCount > 0)
                              CircleAvatar(
                                radius: 10,
                                backgroundColor: AppTheme.primaryColor,
                                child: Text(
                                  '${conversation.unreadCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        onTap: () => _openChat(conversation),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
