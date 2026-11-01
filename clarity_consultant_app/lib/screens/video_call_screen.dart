import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  final String callType;

  const VideoCallScreen({
    super.key,
    required this.roomId,
    required this.receiverId,
    required this.peerName,
    this.peerAvatar,
    required this.isCaller,
    this.callType = 'video',
  });

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final WebRtcService _webrtcService = WebRtcService();
  bool get isAudioCall => widget.callType == 'audio';
  bool _isSpeakerOn = false;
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

  StreamSubscription? _chatSubscription;
  final List<Map<String, dynamic>> _callMessages = [];
  int _unreadMessageCount = 0;
  bool _isChatOpen = false;

  @override
  void initState() {
    super.initState();
    CallNotificationService().cancelCallNotification();
    _initCall();
    _initChatStream();
  }

  Future<void> _initCall() async {
    // Request permissions based on call type
    if (isAudioCall) {
      await [Permission.microphone].request();
      setState(() => _isVideoDisabled = true);
    } else {
      await [Permission.camera, Permission.microphone].request();
    }

    await _webrtcService.initRenderers();
    await _webrtcService.openUserMedia(isVideo: !isAudioCall);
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
          callType: widget.callType,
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
    _chatSubscription?.cancel();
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
    _chatSubscription?.cancel();
    _webrtcService.dispose();
    super.dispose();
  }

  void _initChatStream() {
    _fetchBackendMessages();

    if (FirebaseSignalingService().isInitialized) {
      _chatSubscription = FirebaseSignalingService()
          .listenCallChatMessages(widget.roomId)
          ?.listen((snapshot) {
        if (!mounted) return;
        final myId = ApiService().currentUser?.id ?? 0;
        final List<Map<String, dynamic>> newMsgs = [];
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          newMsgs.add({
            'sender_id': data['sender_id'],
            'sender_name': data['sender_name'] ?? 'User',
            'sender_role': data['sender_role'] ?? 'consultant',
            'message': data['message'] ?? '',
            'created_at': (data['timestamp'] as Timestamp?)?.toDate().toIso8601String() ??
                DateTime.now().toIso8601String(),
          });
        }
        setState(() {
          if (!_isChatOpen && newMsgs.length > _callMessages.length) {
            final added = newMsgs.sublist(_callMessages.length);
            final peerMsgs = added.where((m) => m['sender_id'] != myId).length;
            _unreadMessageCount += peerMsgs;
          }
          _callMessages
            ..clear()
            ..addAll(newMsgs);
        });
      }, onError: (e) {
        debugPrint('Error in call chat listener: $e');
      });
    }
  }

  Future<void> _fetchBackendMessages() async {
    final msgs = await ApiService().getCallMessages(widget.roomId);
    if (mounted && msgs.isNotEmpty) {
      setState(() {
        _callMessages
          ..clear()
          ..addAll(msgs);
      });
    }
  }

  Future<void> _sendCallMessage(String text) async {
    final currentUser = ApiService().currentUser;
    final senderId = currentUser?.id ?? 0;
    final senderName = currentUser?.name ?? 'User';
    final senderRole = currentUser?.role ?? 'consultant';

    // 1. Immediately record in MariaDB database for security auditing & admin dashboard
    ApiService().sendCallMessage(
      roomId: widget.roomId,
      message: text,
      callType: widget.callType,
    );

    // 2. Stream to Firebase for instant peer delivery
    if (FirebaseSignalingService().isInitialized) {
      await FirebaseSignalingService().sendCallChatMessage(
        roomId: widget.roomId,
        senderId: senderId,
        senderName: senderName,
        senderRole: senderRole,
        message: text,
      );
    } else {
      if (mounted) {
        setState(() {
          _callMessages.add({
            'sender_id': senderId,
            'sender_name': senderName,
            'sender_role': senderRole,
            'message': text,
            'created_at': DateTime.now().toIso8601String(),
          });
        });
      }
    }
  }

  void _openChatModal() {
    setState(() {
      _unreadMessageCount = 0;
      _isChatOpen = true;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _InCallChatSheet(
        roomId: widget.roomId,
        peerName: widget.peerName,
        messages: _callMessages,
        onSendMessage: _sendCallMessage,
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _isChatOpen = false);
      }
    });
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
              // 1. Remote Video Stream (Full Screen) or Audio Call Aura
              if (_isConnected && !isAudioCall && _webrtcService.remoteRenderer.srcObject != null)
                RTCVideoView(
                  _webrtcService.remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                // Audio Call & Waiting View
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF020617)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isAudioCall
                                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                    : const Color(0xFF0F766E).withValues(alpha: 0.15),
                              ),
                            ),
                            CircleAvatar(
                              radius: 54,
                              backgroundImage: widget.peerAvatar != null && widget.peerAvatar!.isNotEmpty
                                  ? NetworkImage(widget.peerAvatar!)
                                  : null,
                              child: widget.peerAvatar == null || widget.peerAvatar!.isEmpty
                                  ? const Icon(Icons.person, size: 54, color: Colors.white)
                                  : null,
                            ),
                          ],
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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: isAudioCall
                                ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                : const Color(0xFF0F766E).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isAudioCall
                                  ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
                                  : const Color(0xFF0F766E).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            isAudioCall ? '🎙️ Encrypted HD Voice Consultation' : _callStatusText,
                            style: TextStyle(
                              color: isAudioCall ? const Color(0xFFFBBF24) : Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isAudioCall && _isConnected) ...[
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.graphic_eq_rounded, color: Color(0xFF10B981), size: 18),
                              const SizedBox(width: 6),
                              Text(
                                _formatTimer(_secondsElapsed),
                                style: const TextStyle(
                                  color: Color(0xFF10B981),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

              // 2. Local Video PIP (Only for Video Calls)
              if (!isAudioCall)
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

                      if (isAudioCall)
                        // Loudspeaker Toggle
                        _buildControlButton(
                          icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
                          isActive: _isSpeakerOn,
                          onTap: () {
                            _webrtcService.toggleSpeaker();
                            setState(() => _isSpeakerOn = !_isSpeakerOn);
                          },
                        )
                      else ...[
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
                      ],

                      // In-Call Chat & Security Notes
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _buildControlButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            isActive: _unreadMessageCount > 0,
                            onTap: _openChatModal,
                          ),
                          if (_unreadMessageCount > 0)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$_unreadMessageCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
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

class _InCallChatSheet extends StatefulWidget {
  final String roomId;
  final String peerName;
  final List<Map<String, dynamic>> messages;
  final Future<void> Function(String) onSendMessage;

  const _InCallChatSheet({
    required this.roomId,
    required this.peerName,
    required this.messages,
    required this.onSendMessage,
  });

  @override
  State<_InCallChatSheet> createState() => _InCallChatSheetState();
}

class _InCallChatSheetState extends State<_InCallChatSheet> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ApiService().currentUser?.id ?? 0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.70,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Security Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.security_rounded, color: Color(0xFF10B981), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Secure Call Chat & Notes',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Recorded for security, safety & admin audit',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Message List
          Expanded(
            child: widget.messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_clock_outlined, size: 40, color: Colors.white.withValues(alpha: 0.3)),
                        const SizedBox(height: 10),
                        Text(
                          'No messages yet in this call.',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'All text exchanged is saved for security audit.',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    itemCount: widget.messages.length,
                    itemBuilder: (context, index) {
                      final msg = widget.messages[index];
                      final isMe = (msg['sender_id'] == currentUserId);
                      final senderName = msg['sender_name'] ?? 'User';
                      final senderRole = msg['sender_role'] ?? 'client';
                      final text = msg['message'] ?? '';
                      final isConsultant = (senderRole == 'consultant');

                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.76,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMe
                                ? const Color(0xFF6366F1)
                                : const Color(0xFF1E293B),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMe ? 16 : 4),
                              bottomRight: Radius.circular(isMe ? 4 : 16),
                            ),
                            border: Border.all(
                              color: isMe ? Colors.transparent : Colors.white12,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    isMe ? 'You' : senderName,
                                    style: TextStyle(
                                      color: isMe ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF94A3B8),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isConsultant
                                          ? const Color(0xFF0D9488).withValues(alpha: 0.3)
                                          : const Color(0xFF64748B).withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isConsultant ? 'PRO' : 'CLIENT',
                                      style: TextStyle(
                                        color: isConsultant ? const Color(0xFF2DD4BF) : Colors.white70,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Message Input Field
          Container(
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 10,
              bottom: MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF1E293B),
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Type secure note or message...',
                      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        _sendMessage();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF6366F1),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    onPressed: _isSending ? null : _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);
    _msgController.clear();
    await widget.onSendMessage(text);
    if (mounted) {
      setState(() => _isSending = false);
      _scrollToBottom();
    }
  }
}
