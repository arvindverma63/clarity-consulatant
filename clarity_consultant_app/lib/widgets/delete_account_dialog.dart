import 'package:flutter/material.dart';
import '../constants.dart';
import '../services/api_service.dart';

/// Asks the expert to type DELETE, then deletes the account on the server.
/// Resolves to true once the account is deleted and the expert is signed out.
Future<bool> showDeleteAccountDialog(BuildContext context) async {
  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _DeleteAccountDialog(),
  );
  return deleted == true;
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _deleting = false;
  String? _error;

  bool get _confirmed => _controller.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _error = null;
    });
    final error = await ApiService().deleteAccount();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _deleting = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: AppConstants.callHangup, size: 32),
      title: const Text('Delete your expert account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This permanently deletes:'),
            const SizedBox(height: 8),
            ...const [
              'Your public expert profile, ratings and reviews',
              'Your posts, status updates, comments and followers',
              'Your application, identity details and verification selfie',
              'Your payout details (only the last 4 characters are kept on past payouts)',
            ].map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(child: Text(t)),
                    ],
                  ),
                )),
            const SizedBox(height: 8),
            Text(
              'Withdraw any available earnings first. Payment and payout records are kept as required by law. Clients will see you as "Deleted user" in past chats. This cannot be undone.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            const Text('Type DELETE to confirm'),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              enabled: !_deleting,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(hintText: 'DELETE', isDense: true),
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: textTheme.bodySmall?.copyWith(color: AppConstants.callHangup)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppConstants.callHangup),
          onPressed: _confirmed && !_deleting ? _delete : null,
          child: _deleting
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Delete account'),
        ),
      ],
    );
  }
}
