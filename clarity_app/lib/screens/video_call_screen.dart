import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/webrtc_service.dart';
import '../services/firebase_signaling_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';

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
  StreamSubscription? _firebaseAnswerSub;
  StreamSubscription? _firebaseCandidatesSub;

  int _secondsElapsed = 0;
  bool _isConnected = false;
  String _callStatusText = 'Establishing connection...';
  bool _isAudioMuted = false;
  bool _isVideoDisabled = false;

  @override
  void initState() {
    super.initState();
    CallNotificationService().cancelCallNotification();
    _initCall();
  }

  Future<void> _initCall() async {
    // Request permissions
    await [Permission.camera, Permission.microphone].request();

    await _webrtcService.initRenderers();
    await _webrtcService.openUserMedia(isVideo: true);
    await _webrtcService.createPeerConnectionInstance();

    // Hook up ICE candidate dispatching
    _webrtcService.onIceCandidate = (candidate) {
      if (FirebaseSignalingService().isInitialized) {
        FirebaseSignalingService().sendIceCandidate(
          roomId: widget.roomId,
          candidate: candidate,
          isCaller: widget.isCaller,
        );
      }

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
      CallSoundService().stopAllSounds();
      if (mounted) {
        setState(() {
          _isConnected = true;
          _callStatusText = 'Connected';
        });
        _startDurationTimer();
      }
    };

    // Attach Firebase Remote Candidate Stream (Sub-100ms)
    if (FirebaseSignalingService().isInitialized) {
      _firebaseCandidatesSub = FirebaseSignalingService().listenForRemoteCandidates(
        roomId: widget.roomId,
        isCaller: widget.isCaller,
        onCandidate: (candidate) async {
          await _webrtcService.addIceCandidate({
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          });
        },
      );
    }

    if (widget.isCaller) {
      setState(() => _callStatusText = 'Calling ${widget.peerName}...');
      // Play WhatsApp outgoing calling tone
      CallSoundService().playOutgoingDialing();

      final offer = await _webrtcService.createOffer();

      if (FirebaseSignalingService().isInitialized) {
        final myUser = ApiService().currentUser;
        FirebaseSignalingService().createRoom(
          roomId: widget.roomId,
          callerId: myUser?.id ?? 0,
          receiverId: widget.receiverId,
          callType: 'video',
          offer: offer,
          callerName: myUser?.name,
          callerAvatar: myUser?.avatar,
          callerTitle: myUser?.title,
        );

        _firebaseAnswerSub = FirebaseSignalingService().listenForAnswer(
          roomId: widget.roomId,
          onAnswer: (answer) async {
            await CallSoundService().stopAllSounds();
            await _webrtcService.setRemoteDescription(answer.sdp!, answer.type!);
            if (mounted) {
              setState(() {
                _isConnected = true;
                _callStatusText = 'Connected';
              });
              _startDurationTimer();
            }
          },
          onRejected: () {
            CallSoundService().stopAllSounds();
            _showToast('${widget.peerName} declined the call');
            _cleanupAndExit();
          },
        );
      }

      await ApiService().sendSignal(
        roomId: widget.roomId,
        receiverId: widget.receiverId,
        type: 'offer',
        payload: {'sdp': offer.sdp, 'type': offer.type},
      );
    } else {
      CallSoundService().stopAllSounds();
      setState(() => _callStatusText = 'Joining consultation...');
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
          if (FirebaseSignalingService().isInitialized) {
            FirebaseSignalingService().answerRoom(
              roomId: widget.roomId,
              answer: answer,
            );
          }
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
          _showToast('Consultation declined');
          _cleanupAndExit();
        } else if (status.status == 'ended') {
          _showToast('Consultation ended');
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
    _showToast('The other participant ended the consultation.');
    _cleanupAndExit();
  }

  void _showToast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _hangupCall() async {
    if (widget.isCaller && _secondsElapsed > 0) {
      ApiService().deductCallMinutes(
        roomId: widget.roomId,
        durationSeconds: _secondsElapsed,
        consultantId: widget.receiverId,
      );
    }

    await ApiService().sendSignal(
      roomId: widget.roomId,
      receiverId: widget.receiverId,
      type: 'hangup',
      payload: {'reason': 'user_ended'},
    );

    await ApiService().endCall(widget.roomId);
    _cleanupAndExit();
  }

  void _cleanupAndExit() {
    CallSoundService().stopAllSounds();
    _firebaseAnswerSub?.cancel();
    _firebaseCandidatesSub?.cancel();
    if (FirebaseSignalingService().isInitialized) {
      FirebaseSignalingService().endRoom(widget.roomId);
    }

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
    CallSoundService().stopAllSounds();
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _hangupCall();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Remote Video Stream (Full Screen)
              if (_isConnected && _webrtcService.remoteRenderer.srcObject != null)
                RTCVideoView(
                  _webrtcService.remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                // Elegant Waiting / Ringing Aura
                Container(
                  color: const Color(0xFF0F172A),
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
                        const SizedBox(height: 20),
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
                            valueColor: AlwaysStoppedAnimation<Color>(AppConstants.primaryLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 2. Local Video PIP (Top-Right Floating Stream)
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
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _isVideoDisabled
                      ? const Center(
                          child: Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 30),
                        )
                      : RTCVideoView(
                          _webrtcService.localRenderer,
                          mirror: true,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                ),
              ),

              // 3. Top Call Status & Elapsed Timer
              Positioned(
                top: 20,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _isConnected ? const Color(0xFF10B981) : Colors.amberAccent,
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

              // 4. Floating Glassmorphic In-Call Dock (Bottom)
              Positioned(
                bottom: 30,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 15,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Mute Audio
                      _buildControlButton(
                        icon: _isAudioMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        isActive: _isAudioMuted,
                        onTap: () {
                          _webrtcService.toggleAudio();
                          setState(() => _isAudioMuted = !_isAudioMuted);
                        },
                      ),

                      // Toggle Camera
                      _buildControlButton(
                        icon: _isVideoDisabled ? Icons.videocam_off_rounded : Icons.videocam_rounded,
                        isActive: _isVideoDisabled,
                        onTap: () {
                          _webrtcService.toggleVideo();
                          setState(() => _isVideoDisabled = !_isVideoDisabled);
                        },
                      ),

                      // Flip Front/Rear Camera
                      _buildControlButton(
                        icon: Icons.cameraswitch_rounded,
                        isActive: false,
                        onTap: () => _webrtcService.switchCamera(),
                      ),

                      // Hangup Call
                      Container(
                        decoration: const BoxDecoration(
                          color: AppConstants.callHangup,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          iconSize: 28,
                          icon: const Icon(Icons.call_end_rounded, color: Colors.white),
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
