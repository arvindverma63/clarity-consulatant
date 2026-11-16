import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../constants.dart';
import '../models/post_models.dart';
import '../services/posts_service.dart';

/// What the user chose in the GIF picker: a searched GIF, or a GIF/photo from the phone.
class GifPick {
  final GifItem? gif;
  final String? imageBase64;
  const GifPick({this.gif, this.imageBase64});
}

/// Bottom sheet with GIF search (Giphy, through our server) and a "from phone" option.
Future<GifPick?> showGifPicker(BuildContext context) {
  return showModalBottomSheet<GifPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppConstants.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => const _GifPickerSheet(),
  );
}

class _GifPickerSheet extends StatefulWidget {
  const _GifPickerSheet();

  @override
  State<_GifPickerSheet> createState() => _GifPickerSheetState();
}

class _GifPickerSheetState extends State<_GifPickerSheet> {
  final _input = TextEditingController();
  Timer? _debounce;
  int _token = 0;

  List<GifItem>? _gifs;
  bool _loading = true;
  bool _failed = false;
  bool _configured = true;
  bool _pickingFromPhone = false;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(text.trim()));
  }

  Future<void> _search(String query) async {
    final token = ++_token;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final result = await PostsService().gifs(query);
    if (!mounted || token != _token) return;
    setState(() {
      _loading = false;
      _failed = result == null;
      if (result != null) {
        _configured = result.configured;
        _gifs = result.gifs;
      }
    });
  }

  Future<void> _fromPhone() async {
    if (_pickingFromPhone) return;
    setState(() {
      _pickingFromPhone = true;
      _phoneError = null;
    });
    String? error;
    String? base64;
    try {
      // No resizing: re-encoding would turn an animated GIF into a still image.
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (bytes.length > 8 * 1024 * 1024) {
          error = 'That file is too large (max 8 MB).';
        } else {
          base64 = base64Encode(bytes);
        }
      }
    } catch (_) {
      error = 'Could not open your photos.';
    }
    if (!mounted) return;
    if (base64 != null) {
      Navigator.of(context).pop(GifPick(imageBase64: base64));
      return;
    }
    setState(() {
      _pickingFromPhone = false;
      _phoneError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.8,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: AppConstants.border, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _input,
                enabled: _configured,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search GIFs',
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
                onChanged: _onChanged,
                onSubmitted: (t) => _search(t.trim()),
              ),
            ),
            Expanded(child: _results()),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _pickingFromPhone ? null : _fromPhone,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('GIF or photo from phone'),
                  ),
                  const Spacer(),
                  if (_configured)
                    const Text('Powered by GIPHY', style: TextStyle(fontSize: 11, color: AppConstants.textMuted)),
                ],
              ),
            ),
            if (_phoneError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_phoneError!, style: const TextStyle(fontSize: 13, color: AppConstants.callHangup)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _message(IconData icon, String title, String text, {Widget? action}) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: AppConstants.textMuted),
              const SizedBox(height: 12),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppConstants.textSecondary)),
              if (action != null) ...[const SizedBox(height: 12), action],
            ],
          ),
        ),
      );

  Widget _results() {
    if (!_configured) {
      return _message(
        Icons.gif_box_outlined,
        'GIF search isn\'t available yet',
        'You can still add a GIF or photo saved on your phone.',
        action: FilledButton(onPressed: _pickingFromPhone ? null : _fromPhone, child: const Text('Choose from phone')),
      );
    }
    if (_loading && _gifs == null) return const Center(child: CircularProgressIndicator());
    if (_failed && (_gifs == null || _gifs!.isEmpty)) {
      return _message(
        Icons.cloud_off_rounded,
        'Could not load GIFs',
        'Check your connection and try again.',
        action: OutlinedButton(onPressed: () => _search(_input.text.trim()), child: const Text('Retry')),
      );
    }
    final gifs = _gifs ?? const <GifItem>[];
    if (gifs.isEmpty) {
      return _message(Icons.search_off_rounded, 'No GIFs found', 'Try a different word.');
    }

    return Stack(
      children: [
        GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: gifs.length,
          itemBuilder: (context, i) {
            final gif = gifs[i];
            return Semantics(
              button: true,
              label: 'GIF ${i + 1}',
              child: InkWell(
                onTap: () => Navigator.of(context).pop(GifPick(gif: gif)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: gif.previewUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(color: AppConstants.divider),
                    errorWidget: (_, _, _) => Container(color: AppConstants.divider),
                  ),
                ),
              ),
            );
          },
        ),
        if (_loading) const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
      ],
    );
  }
}
