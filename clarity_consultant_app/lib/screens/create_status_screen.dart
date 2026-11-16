import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/status_service.dart';
import '../constants.dart';

class CreateStatusScreen extends StatefulWidget {
  final bool initialTextMode;
  final String? initialImagePath;

  const CreateStatusScreen({
    super.key,
    this.initialTextMode = false,
    this.initialImagePath,
  });

  @override
  State<CreateStatusScreen> createState() => _CreateStatusScreenState();
}

class _CreateStatusScreenState extends State<CreateStatusScreen> {
  late bool _isTextMode;
  File? _imageFile;
  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _textStatusController = TextEditingController();
  bool _isSubmitting = false;

  final List<Color> _bgColors = const [
    Color(0xFF075E54), // WhatsApp Emerald
    Color(0xFF005C4B), // Dark Teal
    Color(0xFF1E88E5), // Vivid Blue
    Color(0xFF7B1FA2), // Purple
    Color(0xFFC2185B), // Berry / Magenta
    Color(0xFFE65100), // Deep Orange
    Color(0xFF37474F), // Slate Grey
  ];
  int _colorIndex = 0;

  @override
  void initState() {
    super.initState();
    _isTextMode = widget.initialTextMode;
    if (widget.initialImagePath != null) {
      _imageFile = File(widget.initialImagePath!);
    } else if (!_isTextMode) {
      // Prompt photo picker if starting in photo mode and no image provided
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickImage(ImageSource.gallery));
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    _textStatusController.dispose();
    super.dispose();
  }

  void _cycleColor() {
    setState(() {
      _colorIndex = (_colorIndex + 1) % _bgColors.length;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _imageFile = File(picked.path);
          _isTextMode = false;
        });
      } else if (_imageFile == null) {
        // If user canceled and there's no photo yet, switch to text mode
        setState(() {
          _isTextMode = true;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  String _colorToHex(Color c) {
    return '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    if (_isTextMode) {
      final text = _textStatusController.text.trim();
      if (text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter status text.')),
        );
        return;
      }

      setState(() => _isSubmitting = true);
      final res = await StatusService().createStatus(
        caption: text,
        bgColor: _colorToHex(_bgColors[_colorIndex]),
      );
      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (res.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Status uploaded! Disappears in 24 hours.')),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.error ?? 'Failed to upload status.'),
            backgroundColor: AppConstants.callHangup,
          ),
        );
      }
    } else {
      if (_imageFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a photo.')),
        );
        return;
      }

      setState(() => _isSubmitting = true);
      try {
        final bytes = await _imageFile!.readAsBytes();
        final base64String = base64Encode(bytes);

        final res = await StatusService().createStatus(
          imageBase64: base64String,
          caption: _captionController.text.trim(),
        );

        if (!mounted) return;
        setState(() => _isSubmitting = false);

        if (res.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Status uploaded! Disappears in 24 hours.')),
          );
          Navigator.of(context).pop(true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.error ?? 'Failed to upload status.'),
              backgroundColor: AppConstants.callHangup,
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error preparing image: $e'), backgroundColor: AppConstants.callHangup),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isTextMode) {
      return _buildTextMode();
    } else {
      return _buildPhotoMode();
    }
  }

  Widget _buildTextMode() {
    final currentColor = _bgColors[_colorIndex];

    return Theme(
      data: Theme.of(context).copyWith(
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: Colors.white,
          selectionColor: Colors.white38,
          selectionHandleColor: Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: currentColor,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.color_lens_outlined, color: Colors.white, size: 28),
              tooltip: 'Change color',
              onPressed: _cycleColor,
            ),
            IconButton(
              icon: const Icon(Icons.photo_camera_outlined, color: Colors.white, size: 28),
              tooltip: 'Photo status',
              onPressed: () => _pickImage(ImageSource.gallery),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: TextField(
                      controller: _textStatusController,
                      autofocus: true,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      textAlign: TextAlign.center,
                      cursorColor: Colors.white,
                      cursorWidth: 3,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Type a status...',
                        hintStyle: TextStyle(
                          color: Colors.white60,
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                        ),
                        filled: false,
                        fillColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined, size: 14, color: Colors.white70),
                          SizedBox(width: 4),
                          Text(
                            'Expires in 24h',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    FloatingActionButton(
                      backgroundColor: const Color(0xFF00A884),
                      onPressed: _isSubmitting ? null : _submit,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoMode() {
    return Theme(
      data: Theme.of(context).copyWith(
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: Color(0xFF00A884),
          selectionColor: Colors.white24,
          selectionHandleColor: Color(0xFF00A884),
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.title_rounded, color: Colors.white, size: 28),
              tooltip: 'Text status',
              onPressed: () {
                setState(() {
                  _isTextMode = true;
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.photo_library_outlined, color: Colors.white, size: 28),
              tooltip: 'Gallery',
              onPressed: () => _pickImage(ImageSource.gallery),
            ),
            IconButton(
              icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 28),
              tooltip: 'Camera',
              onPressed: () => _pickImage(ImageSource.camera),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: _imageFile != null
                      ? Image.file(_imageFile!, fit: BoxFit.contain)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_photo_alternate_outlined, size: 64, color: Colors.white54),
                            const SizedBox(height: 16),
                            TextButton.icon(
                              icon: const Icon(Icons.photo_library, color: Colors.white),
                              label: const Text('Select photo from gallery', style: TextStyle(color: Colors.white)),
                              onPressed: () => _pickImage(ImageSource.gallery),
                            ),
                          ],
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2C34),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: TextField(
                          controller: _captionController,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(color: Colors.white, fontSize: 16),
                          cursorColor: const Color(0xFF00A884),
                          decoration: const InputDecoration(
                            hintText: 'Add a caption...',
                            hintStyle: TextStyle(color: Colors.white54, fontSize: 16),
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 14),
                            icon: Icon(Icons.edit_note_rounded, color: Colors.white70),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FloatingActionButton(
                      backgroundColor: const Color(0xFF00A884),
                      onPressed: _isSubmitting ? null : _submit,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
