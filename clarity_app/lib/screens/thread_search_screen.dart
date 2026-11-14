import 'dart:async';
import 'package:flutter/material.dart';
import '../constants.dart';
import '../services/posts_service.dart';
import '../widgets/thread_list.dart';
import '../widgets/ui.dart';

/// Search threads by their text or by the professional's name or title.
class ThreadSearchScreen extends StatefulWidget {
  const ThreadSearchScreen({super.key});

  @override
  State<ThreadSearchScreen> createState() => _ThreadSearchScreenState();
}

class _ThreadSearchScreenState extends State<ThreadSearchScreen> {
  final _input = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    setState(() {}); // show or hide the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(text));
  }

  void _search(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q != _query && mounted) setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    final query = _query;
    return Scaffold(
      backgroundColor: AppConstants.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _input,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search threads or professionals',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: _onChanged,
          onSubmitted: _search,
        ),
        actions: [
          if (_input.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _input.clear();
                _search('');
              },
            ),
        ],
      ),
      body: query.isEmpty
          ? const EmptyState(
              icon: Icons.search_rounded,
              title: 'Search threads',
              message: 'Type a topic, a word from a thread, or a professional\'s name.',
            )
          : ThreadList(
              key: ValueKey(query),
              loader: (beforeId, _) => PostsService().feed(beforeId: beforeId, query: query),
              empty: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'No threads found',
                message: 'Nothing matches "$query". Try a different word.',
              ),
            ),
    );
  }
}
