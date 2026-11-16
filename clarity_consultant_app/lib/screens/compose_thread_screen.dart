import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/api_service.dart';
import '../services/posts_service.dart';
import '../widgets/ui.dart';

/// Write a thread (text and/or one photo). Pops with the created [Post].
class ComposeThreadScreen extends StatefulWidget {
  const ComposeThreadScreen({super.key});

  @override
  State<ComposeThreadScreen> createState() => _ComposeThreadScreenState();
}

class _ComposeThreadScreenState extends State<ComposeThreadScreen> {
  static const _maxLength = 2000;

  final _input = TextEditingController();
  XFile? _photo;
  bool _posting = false;

  bool get _hasContent => _input.text.trim().isNotEmpty || _photo != null;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppConstants.callHangup));
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from photos'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 1600, maxHeight: 1600);
      if (picked != null && mounted) setState(() => _photo = picked);
    } catch (_) {
      _toast('Could not open ${source == ImageSource.camera ? 'the camera' : 'your photos'}.');
    }
  }

  Future<void> _post() async {
    if (!_hasContent || _posting) return;
    FocusScope.of(context).unfocus();
    setState(() => _posting = true);

    String? imageBase64;
    if (_photo != null) {
      final bytes = await _photo!.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        if (mounted) setState(() => _posting = false);
        _toast('That photo is too large (max 8 MB).');
        return;
      }
      imageBase64 = base64Encode(bytes);
    }

    final (post, error) = await PostsService().create(_input.text.trim(), imageBase64: imageBase64);
    if (!mounted) return;
    if (post == null) {
      setState(() => _posting = false);
      _toast(error ?? 'Could not post');
      return;
    }
    Navigator.of(context).pop<Post>(post);
  }

  Future<bool> _confirmDiscard() async {
    if (!_hasContent || _posting) return !_posting;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this thread?'),
        content: const Text('What you wrote will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep writing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard')),
        ],
      ),
    );
    return discard == true;
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final name = user?.name.trim().isNotEmpty == true ? user!.name.trim() : 'You';
    final remaining = _maxLength - _input.text.characters.length;

    return PopScope(
      canPop: !_hasContent && !_posting,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard()) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const CloseButton(),
          title: const Text('New thread'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: _hasContent && !_posting ? _post : null,
                child: _posting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Post'),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppAvatar(name: name, url: user?.avatar, size: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _input,
                          autofocus: true,
                          enabled: !_posting,
                          minLines: 4,
                          maxLines: null,
                          maxLength: _maxLength,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(fontSize: 16, height: 1.45),
                          decoration: const InputDecoration(
                            hintText: 'Share a tip, an update or an answer to a common question',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            counterText: '',
                            contentPadding: EdgeInsets.only(top: 8),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  if (_photo != null) ...[
                    const SizedBox(height: 12),
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(File(_photo!.path), fit: BoxFit.cover, width: double.infinity),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filled(
                            tooltip: 'Remove photo',
                            style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                            onPressed: _posting ? null : () => setState(() => _photo = null),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppConstants.border))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: _posting ? null : _pickPhoto,
                        icon: const Icon(Icons.image_outlined),
                        label: Text(_photo == null ? 'Add photo' : 'Change photo'),
                      ),
                      const Spacer(),
                      if (remaining <= 200)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            '$remaining',
                            style: TextStyle(
                              fontSize: 13,
                              color: remaining <= 20 ? AppConstants.callHangup : AppConstants.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
