import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/webrtc_service.dart';

class VideoCallScreen extends StatefulWidget {
  final String roomId;
  final int receiverId;
  final String peerName;
  final String? peerAvatar;
  final bool isCaller;

  const VideoCallScreen({
    super.key,
    required this.roomId,
    required this.receiverId,
    required this.peerName,
    this.peerAvatar,
    required this.isCaller,
  });

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final WebRtcService _webrtcService = WebRtcService();
  Timer? _signalingTimer;
  Timer? _callDurationTimer;
  Timer? _statusCheckTimer;

  int _secondsElapsed = 0;
  bool _isConnected = false;
  String _callStatusText = 'Connecting...';
  bool _isAudioMuted = false;
  bool _isVideoDisabled = false;

  @override
  void initState() {
    super.initState();
    _initCall();
  }

  Future<void> _initCall() async {
    // Request permissions
    await [Permission.camera, Permission.microphone].request();

    await _webrtcService.initRenderers();
    await _webrtcService.openUserMedia(isVideo: true);
    await _webrtcService.createPeerConnectionInstance();

    // Hook up ICE candidates dispatch
    _webrtcService.onIceCandidate = (candidate) {
      ApiService().sendSignal(
        roomId: widget.roomId,
        receiverId: widget.receiverId,
        type: 'candidate',
        payload: {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      );
    };

    _webrtcService.onRemoteStreamAdded = () {
      if (mounted) {
        setState(() {
          _isConnected = true;
          _callStatusText = 'Connected';
        });
        _startDurationTimer();
      }
    };

    if (widget.isCaller) {
      setState(() => _callStatusText = 'Calling ${widget.peerName}...');
      // Caller creates offer
      final offer = await _webrtcService.createOffer();
      await ApiService().sendSignal(
        roomId: widget.roomId,
        receiverId: widget.receiverId,
        type: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type},
      );
    } else {
      setState(() => _callStatusText = 'Joining room...');
    }

    _startSignalingLoop();
    _startStatusCheckLoop();
  }

  void _startSignalingLoop() {
    _signalingTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
      final signals = await ApiService().getSignals(widget.roomId);
      for (var sig in signals) {
        final type = sig['type'];
        final payload = sig['payload'];

        if (type == 'offer' && !widget.isCaller) {
          final sdp = payload['sdp'];
          final offerType = payload['type'];
          await _webrtcService.setRemoteDescription(sdp, offerType);
          final answer = await _webrtcService.createAnswer();
          await ApiService().sendSignal(
            roomId: widget.roomId,
            receiverId: widget.receiverId,
            type: 'answer',
            payload: {'sdp': answer.sdp, 'type': answer.type},
          );
        } else if (type == 'answer' && widget.isCaller) {
          final sdp = payload['sdp'];
          final answerType = payload['type'];
          await _webrtcService.setRemoteDescription(sdp, answerType);
          if (mounted) {
            setState(() {
              _isConnected = true;
              _callStatusText = 'Connected';
            });
            _startDurationTimer();
          }
        } else if (type == 'candidate') {
          await _webrtcService.addIceCandidate(Map<String, dynamic>.from(payload));
        } else if (type == 'hangup') {
          _handleRemoteHangup();
        }
      }
    });
  }

  void _startStatusCheckLoop() {
    _statusCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      final status = await ApiService().getCallStatus(widget.roomId);
      if (status != null && mounted) {
        if (status.status == 'rejected') {
          _showCallToast('Call was declined');
          _cleanupAndExit();
        } else if (status.status == 'ended') {
          _showCallToast('Call ended');
          _cleanupAndExit();
        }
      }
    });
  }

  void _startDurationTimer() {
    if (_callDurationTimer != null) return;
    _callDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() => _secondsElapsed++);
      }
    });
  }

  void _handleRemoteHangup() {
    _showCallToast('The other participant hung up.');
    _cleanupAndExit();
  }

  void _showCallToast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _hangupCall() async {
    // Notify peer
    await ApiService().sendSignal(
      roomId: widget.roomId,
      receiverId: widget.receiverId,
      type: 'hangup',
      payload: {'reason': 'user_ended'},
    );

    // Call end endpoint
    await ApiService().endCall(widget.roomId);
    _cleanupAndExit();
  }

  void _cleanupAndExit() {
    _signalingTimer?.cancel();
    _callDurationTimer?.cancel();
    _statusCheckTimer?.cancel();
    _webrtcService.dispose();

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _signalingTimer?.cancel();
    _callDurationTimer?.cancel();
    _statusCheckTimer?.cancel();
    _webrtcService.dispose();
    super.dispose();
  }

  String _formatTimer(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _hangupCall();
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Remote Video (Full Screen)
              if (_isConnected && _webrtcService.remoteRenderer.srcObject != null)
                RTCVideoView(
                  _webrtcService.remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                // Waiting / Ringing Remote Placeholder
                Container(
                  color: const Color(0xFF1E293B),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 54,
                          backgroundImage: widget.peerAvatar != null
                              ? NetworkImage(widget.peerAvatar!)
                              : null,
                          child: widget.peerAvatar == null
                              ? const Icon(Icons.person, size: 54, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          widget.peerName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _callStatusText,
                          style: const TextStyle(color: Colors.white70, fontSize: 14),
                        ),
                        const SizedBox(height: 24),
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 2. Local Video PIP (Top-Right Floating Preview)
              Positioned(
                top: 20,
                right: 20,
                child: Container(
                  width: 110,
                  height: 155,
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white24, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _isVideoDisabled
                      ? const Center(
                          child: Icon(Icons.videocam_off, color: Colors.white70, size: 30),
                        )
                      : RTCVideoView(
                          _webrtcService.localRenderer,
                          mirror: true,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                ),
              ),

              // 3. Header: Peer name and Call duration timer
              Positioned(
                top: 20,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _isConnected ? Colors.greenAccent : Colors.amberAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isConnected ? _formatTimer(_secondsElapsed) : 'Connecting...',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. In-Call Control Bar (Bottom Floating Dock)
              Positioned(
                bottom: 30,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withOpacity(0.85),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Mute Audio
                      _buildControlButton(
                        icon: _isAudioMuted ? Icons.mic_off : Icons.mic,
                        isActive: _isAudioMuted,
                        onTap: () {
                          _webrtcService.toggleAudio();
                          setState(() => _isAudioMuted = !_isAudioMuted);
                        },
                      ),

                      // Toggle Video
                      _buildControlButton(
                        icon: _isVideoDisabled ? Icons.videocam_off : Icons.videocam,
                        isActive: _isVideoDisabled,
                        onTap: () {
                          _webrtcService.toggleVideo();
                          setState(() => _isVideoDisabled = !_isVideoDisabled);
                        },
                      ),

                      // Switch Camera
                      _buildControlButton(
                        icon: Icons.cameraswitch,
                        isActive: false,
                        onTap: () => _webrtcService.switchCamera(),
                      ),

                      // Hangup Call
                      Container(
                        decoration: const BoxDecoration(
                          color: AppConstants.callHangupColor,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          iconSize: 28,
                          icon: const Icon(Icons.call_end, color: Colors.white),
                          onPressed: _hangupCall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isActive ? Colors.white : Colors.white24,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: isActive ? AppConstants.textPrimary : Colors.white),
        onPressed: onTap,
      ),
    );
  }
}
