import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

class CallScreen extends StatefulWidget {
  final String callType;

  const CallScreen({super.key, required this.callType});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();

  MediaStream? _localStream;

  bool _isLoading = true;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isCameraReady = false;

  String? _errorMessage;

  bool get isVideoCall => widget.callType == 'Video Call';

  @override
  void initState() {
    super.initState();
    _startLocalMedia();
  }

  Future<void> _startLocalMedia() async {
    try {
      await _localRenderer.initialize();

      final microphonePermission = await Permission.microphone.request();

      if (!microphonePermission.isGranted) {
        throw Exception('Microphone permission is required.');
      }

      if (isVideoCall) {
        final cameraPermission = await Permission.camera.request();

        if (!cameraPermission.isGranted) {
          throw Exception('Camera permission is required for video calls.');
        }
      }

      final mediaConstraints = <String, dynamic>{
        'audio': true,
        'video': isVideoCall
            ? {
                'facingMode': 'user',
                'width': {'ideal': 1280},
                'height': {'ideal': 720},
              }
            : false,
      };

      final stream = await navigator.mediaDevices.getUserMedia(
        mediaConstraints,
      );

      if (!mounted) {
        await stream.dispose();
        return;
      }

      _localStream = stream;

      if (isVideoCall) {
        _localRenderer.srcObject = stream;
        _isCameraReady = true;
      }

      setState(() {
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  void _toggleMicrophone() {
    final audioTracks = _localStream?.getAudioTracks() ?? [];

    if (audioTracks.isEmpty) return;

    setState(() {
      _isMuted = !_isMuted;

      for (final track in audioTracks) {
        track.enabled = !_isMuted;
      }
    });
  }

  void _toggleCamera() {
    final videoTracks = _localStream?.getVideoTracks() ?? [];

    if (videoTracks.isEmpty) return;

    setState(() {
      _isCameraOff = !_isCameraOff;

      for (final track in videoTracks) {
        track.enabled = !_isCameraOff;
      }
    });
  }

  Future<void> _switchCamera() async {
    final videoTracks = _localStream?.getVideoTracks() ?? [];

    if (videoTracks.isEmpty) return;

    try {
      await Helper.switchCamera(videoTracks.first);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Camera switch failed: $error')));
    }
  }

  Future<void> _endCall() async {
    await _disposeMedia();

    if (!mounted) return;

    Navigator.pop(context);
  }

  Future<void> _disposeMedia() async {
    try {
      _localRenderer.srcObject = null;

      final stream = _localStream;
      _localStream = null;

      if (stream != null) {
        for (final track in stream.getTracks()) {
          await track.stop();
        }

        await stream.dispose();
      }

      await _localRenderer.dispose();
    } catch (error) {
      debugPrint('Media cleanup error: $error');
    }
  }

  @override
  void dispose() {
    _localRenderer.srcObject = null;

    final stream = _localStream;
    _localStream = null;

    if (stream != null) {
      for (final track in stream.getTracks()) {
        track.stop();
      }
      stream.dispose();
    }

    _localRenderer.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF173D3A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF173D3A),
        foregroundColor: Colors.white,
        title: Text(widget.callType),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Center(child: _buildCallContent())),

            if (_errorMessage == null && !_isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Local media test · No remote user connected',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ),

            _buildControls(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildCallContent() {
    if (_isLoading) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.white),
          SizedBox(height: 20),
          Text(
            'Requesting camera and microphone...',
            style: TextStyle(color: Colors.white),
          ),
        ],
      );
    }

    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 55),
            const SizedBox(height: 20),
            const Text(
              'Media access unavailable',
              style: TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () => openAppSettings(),
              child: const Text('Open App Settings'),
            ),
            TextButton(
              onPressed: _startLocalMedia,
              child: const Text(
                'Try Again',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    if (!isVideoCall) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 65,
            backgroundColor: Colors.white24,
            child: Icon(Icons.person, color: Colors.white, size: 65),
          ),
          const SizedBox(height: 25),
          const Text(
            'ConnectCare Support',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Microphone stream is active locally',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: _isCameraOff || !_isCameraReady
              ? const ColoredBox(
                  color: Color(0xFF102D2B),
                  child: Center(
                    child: Icon(
                      Icons.videocam_off,
                      color: Colors.white,
                      size: 65,
                    ),
                  ),
                )
              : RTCVideoView(
                  _localRenderer,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
        ),
        const Positioned(
          left: 16,
          top: 16,
          child: Text(
            'Local camera preview',
            style: TextStyle(
              color: Colors.white,
              backgroundColor: Colors.black54,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _controlButton(
          icon: _isMuted ? Icons.mic_off : Icons.mic,
          label: _isMuted ? 'Unmute' : 'Mute',
          onPressed: _toggleMicrophone,
          active: _isMuted,
        ),

        if (isVideoCall) ...[
          _controlButton(
            icon: _isCameraOff ? Icons.videocam_off : Icons.videocam,
            label: _isCameraOff ? 'Camera On' : 'Camera Off',
            onPressed: _toggleCamera,
            active: _isCameraOff,
          ),
          _controlButton(
            icon: Icons.flip_camera_android,
            label: 'Flip',
            onPressed: _switchCamera,
          ),
        ],

        _controlButton(
          icon: Icons.call_end,
          label: 'End',
          onPressed: _endCall,
          active: true,
          endCall: true,
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool active = false,
    bool endCall = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filled(
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: endCall
                ? Colors.red
                : active
                ? Colors.white
                : Colors.white24,
            foregroundColor: active && !endCall ? Colors.black : Colors.white,
            fixedSize: const Size(58, 58),
          ),
          icon: Icon(icon),
        ),
        const SizedBox(height: 7),
        Text(label, style: const TextStyle(color: Colors.white)),
      ],
    );
  }
}
