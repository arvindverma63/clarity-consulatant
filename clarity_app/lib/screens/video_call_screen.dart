import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/webrtc_service.dart';
import '../services/firebase_signaling_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';
import '../services/face_guard_service.dart';
import '../widgets/ui.dart';
import 'main_shell_screen.dart';

class VideoCallScreen extends StatefulWidget {
  final String roomId;
  final int receiverId;
  final String peerName;
  final String? peerAvatar;
  final bool isCaller;

  final String callType;
  final int? maxDurationSeconds;

  const VideoCallScreen({
    super.key,
    required this.roomId,
    required this.receiverId,
    required this.peerName,
    this.peerAvatar,
    required this.isCaller,
    this.callType = 'video',
    this.maxDurationSeconds,
  });

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final WebRtcService _webrtcService = WebRtcService();
  final GlobalKey _callViewKey = GlobalKey();
  bool get isAudioCall => widget.callType == 'audio';
  bool _isSpeakerOn = false;
  Timer? _signalingTimer;
  Timer? _callDurationTimer;
  Timer? _statusCheckTimer;
  StreamSubscription? _firebaseAnswerSub;
  StreamSubscription? _firebaseCandidatesSub;
  StreamSubscription? _roomEventsSub;
  bool _violationAlertShown = false;

  int _secondsElapsed = 0;
  int? _maxAllowedSeconds;
  bool _warningShown = false;
  final ValueNotifier<int> _remainingNotifier = ValueNotifier<int>(0);
  BuildContext? _talktimeDialogContext;
  bool _isConnected = false;
  String _callStatusText = 'Establishing connection...';
  bool _isAudioMuted = false;
  bool _isVideoDisabled = false;

  StreamSubscription? _chatSubscription;
  final List<Map<String, dynamic>> _callMessages = [];
  int _unreadMessageCount = 0;
  bool _isChatOpen = false;
  bool _hasExited = false;
  bool _canPopNow = false;
  bool _answerApplied = false;
  bool _deductionDone = false;

  // Face-guard: blur local PIP + pause video when user leaves camera
  final FaceGuardService _faceGuard = FaceGuardService();
  bool _faceHidden = false;

  // Auto-screenshot for moderation
  Timer? _screenshotTimer;

  // Teleprompter
  bool _teleprompterVisible = false;
  String _teleprompterText = '';
  final ScrollController _teleprompterScroll = ScrollController();
  Timer? _teleprompterScrollTimer;
  double _teleprompterSpeed = 40; // px per second

  @override
  void initState() {
    super.initState();
    CallNotificationService().cancelCallNotification();
    CallNotificationService().setCallActive(true);
    if (widget.maxDurationSeconds != null && widget.maxDurationSeconds! > 0) {
      _maxAllowedSeconds = widget.maxDurationSeconds;
    }
    _loadCallLimit();
    _initCall();
    _initChatStream();
    _initRoomEventsListener();
  }

  Future<void> _loadCallLimit() async {
    if (!widget.isCaller) return;
    try {
      final wallet = await ApiService().getWalletDetails();
      if (wallet != null && mounted) {
        final mins = (wallet['available_minutes'] as num?)?.toInt() ?? 0;
        setState(() {
          _maxAllowedSeconds = mins > 0 ? (mins * 60) : 60;
        });
      }
    } catch (_) {}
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
      // Force UI refresh when first remote video frame renders
      _webrtcService.remoteRenderer.onFirstFrameRendered = () {
        if (mounted) setState(() {});
      };
      if (mounted) {
        setState(() {
          _isConnected = true;
          _callStatusText = 'Connected';
        });
        _startDurationTimer();
        // Start face guard only for video calls, once remote stream arrives
        if (!isAudioCall) {
          _startFaceGuard();
        }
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
            if (_answerApplied) return;
            _answerApplied = true;
            await CallSoundService().stopAllSounds();
            try {
              await _webrtcService.setRemoteDescription(answer.sdp!, answer.type!);
            } catch (e) {
              debugPrint('setRemoteDescription (firebase answer) error: $e');
            }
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
          if (!_answerApplied) {
            _answerApplied = true;
            final sdp = payload['sdp']?.toString();
            final answerType = payload['type']?.toString();
            if (sdp != null && answerType != null) {
              try {
                await _webrtcService.setRemoteDescription(sdp, answerType);
              } catch (e) {
                debugPrint('setRemoteDescription (poll answer) error: $e');
              }
            }
          }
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

        if (status.maxDurationSeconds != null && status.maxDurationSeconds! > 0) {
          _maxAllowedSeconds ??= status.maxDurationSeconds;
        }

        final myId = ApiService().currentUser?.id ?? 0;
        if (status.hasViolation && status.violationOffenderId == myId && !_violationAlertShown) {
          _violationAlertShown = true;
          _showViolationWarningAlert();
        }
      }
    });
  }

  void _startDurationTimer() {
    if (_callDurationTimer != null) return;
    _startScreenshotTimer();
    _callDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);

      if (_maxAllowedSeconds != null) {
        final remaining = _maxAllowedSeconds! - _secondsElapsed;
        if (remaining > 0) {
          _remainingNotifier.value = remaining;
        }

        // Show alert in the middle of talk 30 seconds before ending
        if (remaining <= 30 && remaining > 0 && !_warningShown) {
          _warningShown = true;
          _showTalktimeEndingAlert(remaining);
          if (widget.isCaller) {
            FirebaseSignalingService().sendTalktimeWarning(
              roomId: widget.roomId,
              remainingSeconds: remaining,
            );
          }
        } else if (remaining <= 0) {
          if (_talktimeDialogContext != null && mounted) {
            try {
              Navigator.of(_talktimeDialogContext!).pop();
            } catch (_) {}
            _talktimeDialogContext = null;
          }
          _showToast('Consultation talktime expired.');
          _hangupCall();
        }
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
    if (_hasExited) return;

    ApiService().sendSignal(
      roomId: widget.roomId,
      receiverId: widget.receiverId,
      type: 'hangup',
      payload: {'reason': 'user_ended'},
    ).catchError((_) => false);

    ApiService().endCall(widget.roomId).catchError((_) => false);

    _cleanupAndExit();
  }

  void _cleanupAndExit() {
    if (_hasExited) return;
    _hasExited = true;

    if (widget.isCaller && _isConnected && _secondsElapsed > 0 && !_deductionDone) {
      _deductionDone = true;
      ApiService().deductCallMinutes(
        roomId: widget.roomId,
        durationSeconds: _secondsElapsed,
        consultantId: widget.receiverId,
      ).catchError((_) => false);
    }

    CallSoundService().stopAllSounds();
    CallNotificationService().setCallActive(false);

    _signalingTimer?.cancel();
    _callDurationTimer?.cancel();
    _statusCheckTimer?.cancel();
    _firebaseAnswerSub?.cancel();
    _firebaseCandidatesSub?.cancel();
    _chatSubscription?.cancel();
    _roomEventsSub?.cancel();

    if (FirebaseSignalingService().isInitialized) {
      FirebaseSignalingService().endRoom(widget.roomId);
    }

    _canPopNow = true;

    if (mounted) {
      if (_isChatOpen) {
        try {
          Navigator.of(context).pop();
        } catch (_) {}
      }
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShellScreen()),
        );
      }
    }

    Future.microtask(() async {
      try {
        await _webrtcService.dispose();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    CallNotificationService().setCallActive(false);
    CallSoundService().stopAllSounds();
    _signalingTimer?.cancel();
    _callDurationTimer?.cancel();
    _statusCheckTimer?.cancel();
    _chatSubscription?.cancel();
    _roomEventsSub?.cancel();
    _screenshotTimer?.cancel();
    _teleprompterScrollTimer?.cancel();
    _teleprompterScroll.dispose();
    _faceGuard.dispose();
    _webrtcService.dispose();
    _remainingNotifier.dispose();
    _talktimeDialogContext = null;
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
            'sender_role': data['sender_role'] ?? 'client',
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
    final senderRole = currentUser?.role ?? 'client';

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

  void _initRoomEventsListener() {
    _roomEventsSub = FirebaseSignalingService().listenForRoomEvents(
      roomId: widget.roomId,
      onEvent: (data) {
        if (!mounted) return;
        // Caller: treat accepted status as connected (covers Firebase path failures)
        if (widget.isCaller && data['status'] == 'accepted' && !_isConnected) {
          setState(() {
            _isConnected = true;
            _callStatusText = 'Connected';
          });
          _startDurationTimer();
        }
        final alert = data['violation_alert'] as Map<String, dynamic>?;
        if (alert != null) {
          final myId = ApiService().currentUser?.id ?? 0;
          final reportedId = int.tryParse(alert['reported_user_id']?.toString() ?? '0') ?? 0;
          if (reportedId == myId && !_violationAlertShown) {
            _violationAlertShown = true;
            _showViolationWarningAlert();
          }
        }

        final talktimeAlert = data['talktime_warning'] as Map<String, dynamic>?;
        if (talktimeAlert != null && !_warningShown) {
          final rem = (talktimeAlert['remaining_seconds'] as num?)?.toInt() ?? 30;
          _warningShown = true;
          _showTalktimeEndingAlert(rem);
        }
      },
    );
  }

  void _startFaceGuard() {
    _faceGuard.onFaceChanged = (hasFace) {
      if (!mounted) return;
      _setFaceGuardHidden(!hasFace);
    };
    _faceGuard.start(_webrtcService.localRenderer);
  }

  void _setFaceGuardHidden(bool hidden) {
    if (!mounted) return;
    // Don't interfere when user has manually disabled camera
    if (hidden && _isVideoDisabled) return;
    // Pause / resume the actual video track so remote also sees nothing
    final src = _webrtcService.localRenderer.srcObject;
    src?.getVideoTracks().forEach((t) => t.enabled = !hidden);
    setState(() => _faceHidden = hidden);
  }

  void _startScreenshotTimer() {
    _screenshotTimer?.cancel();
    _screenshotTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!mounted || !_isConnected) return;
      final bytes = await _captureCallScreenshot();
      if (bytes != null) {
        ApiService().uploadCallScreenshot(widget.roomId, bytes);
      }
    });
  }

  void _toggleTeleprompter() {
    if (!_teleprompterVisible && _teleprompterText.isEmpty) {
      _showTeleprompterEditor();
    } else {
      setState(() => _teleprompterVisible = !_teleprompterVisible);
      if (_teleprompterVisible) {
        _startTeleprompterScroll();
      } else {
        _teleprompterScrollTimer?.cancel();
      }
    }
  }

  void _startTeleprompterScroll() {
    _teleprompterScrollTimer?.cancel();
    const tickMs = 50;
    final pxPerTick = _teleprompterSpeed * tickMs / 1000;
    _teleprompterScrollTimer = Timer.periodic(const Duration(milliseconds: tickMs), (_) {
      if (!mounted || !_teleprompterScroll.hasClients) return;
      final max = _teleprompterScroll.position.maxScrollExtent;
      final cur = _teleprompterScroll.offset;
      if (cur >= max) {
        _teleprompterScrollTimer?.cancel();
      } else {
        _teleprompterScroll.jumpTo((cur + pxPerTick).clamp(0.0, max));
      }
    });
  }

  Future<void> _showTeleprompterEditor() async {
    final ctrl = TextEditingController(text: _teleprompterText);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF161F30),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Text('Teleprompter script', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 20), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 8,
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Type or paste your script here…',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF0B0F19),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppConstants.primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () => Navigator.pop(context, ctrl.text.trim()),
                  child: const Text('Start Teleprompter', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (result != null && result.isNotEmpty) {
      setState(() {
        _teleprompterText = result;
        _teleprompterVisible = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_teleprompterScroll.hasClients) _teleprompterScroll.jumpTo(0);
        _startTeleprompterScroll();
      });
    }
  }

  Future<Uint8List?> _captureCallScreenshot() async {
    try {
      final boundary = _callViewKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 1.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          return byteData.buffer.asUint8List();
        }
      }
    } catch (e) {
      debugPrint('Call screenshot capture error: $e');
    }
    try {
      return await _webrtcService.captureRemoteFrame();
    } catch (e) {
      debugPrint('Remote frame capture error: $e');
    }
    return null;
  }

  void _showReportViolationSheet() {
    String selectedReason = 'Adult / Explicit / Nude Content';
    bool hangupImmediately = true;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0F172A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: const [
                  Icon(Icons.shield_rounded, color: Colors.redAccent, size: 24),
                  SizedBox(width: 10),
                  Text(
                    'Report Inappropriate Content',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'A live screenshot of this call and the participant details will be securely sent to the Admin team for review.',
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              const Text(
                'Select Violation Reason:',
                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ...[
                'Adult / Explicit / Nude Content',
                'Abusive or Harassing Behavior',
                'Violence or Threatening Behavior',
                'Other Prohibited Behavior',
              ].map((reason) => RadioListTile<String>(
                    value: reason,
                    groupValue: selectedReason,
                    activeColor: Colors.redAccent,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(reason, style: const TextStyle(color: Colors.white, fontSize: 14)),
                    onChanged: (val) {
                      if (val != null) setSheetState(() => selectedReason = val);
                    },
                  )),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: hangupImmediately,
                activeColor: Colors.redAccent,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('End call immediately for safety', style: TextStyle(color: Colors.white, fontSize: 14)),
                onChanged: (val) => setSheetState(() => hangupImmediately = val ?? true),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  icon: isSubmitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                  label: Text(
                    isSubmitting ? 'Capturing & Submitting...' : 'Capture Screenshot & Report',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setSheetState(() => isSubmitting = true);
                          final bytes = await _captureCallScreenshot();
                          final b64 = bytes != null ? base64Encode(bytes) : null;

                          final res = await ApiService().reportViolation(
                            roomId: widget.roomId,
                            offenderId: widget.receiverId,
                            reason: selectedReason,
                            type: 'video_call',
                            screenshotBase64: b64,
                          );

                          // Broadcast alert to room
                          FirebaseSignalingService().sendViolationAlert(
                            roomId: widget.roomId,
                            reportedUserId: widget.receiverId,
                            reason: selectedReason,
                          );

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (mounted) {
                            _showToast(res['success'] == true
                                ? 'Screenshot & report submitted to Admin.'
                                : (res['message'] ?? 'Report submitted.'));
                            if (hangupImmediately) {
                              _hangupCall();
                            }
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showViolationWarningAlert() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFEF4444), width: 2),
        ),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Violation Warning',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          '🚨 Inappropriate, adult, or abusive behavior was detected or reported during this call.\n\nA live screenshot has been captured and transmitted to the administration team.\n\nContinued violations will result in immediate permanent account termination.',
          style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('I Understand', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showTalktimeEndingAlert(int initialRemaining) {
    if (!mounted) return;
    _remainingNotifier.value = initialRemaining;

    try {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        _talktimeDialogContext = ctx;
        return AlertDialog(
          backgroundColor: const Color(0xFF0F172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFF59E0B), width: 2),
          ),
          title: Row(
            children: const [
              Icon(Icons.hourglass_bottom_rounded, color: Color(0xFFF59E0B), size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Talktime Ending Soon',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You have less than 30 seconds remaining in your consultation. The call will automatically disconnect when time runs out.',
                style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 16),
              Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: _remainingNotifier,
                  builder: (_, rem, _) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined, color: Color(0xFFF59E0B), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            '$rem seconds remaining',
                            style: const TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                _talktimeDialogContext = null;
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.black87,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('I Understand', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    ).then((_) {
      _talktimeDialogContext = null;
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
      canPop: _canPopNow,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _hangupCall();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: RepaintBoundary(
            key: _callViewKey,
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
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0D1B2A), Color(0xFF0A0E17)],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppAvatar(name: widget.peerName, url: widget.peerAvatar, size: 120),
                        const SizedBox(height: 24),
                        Text(
                          widget.peerName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isAudioCall && _isConnected
                              ? (_maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0
                                  ? '${_formatTimer(_secondsElapsed)} (${_maxAllowedSeconds! - _secondsElapsed}s left)'
                                  : _formatTimer(_secondsElapsed))
                              : (isAudioCall && !_isConnected ? 'Calling…' : _callStatusText),
                          style: TextStyle(
                            color: (_maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0)
                                ? const Color(0xFFF59E0B)
                                : Colors.white70,
                            fontSize: 15,
                            fontWeight: (_maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0)
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        // Show "Waiting for video…" when connected but stream not yet received
                        if (_isConnected && !isAudioCall) ...[
                          const SizedBox(height: 20),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF14B8A6),
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Waiting for video…',
                                style: TextStyle(color: Color(0xFF14B8A6), fontSize: 13),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

              // Teleprompter overlay
              if (_teleprompterVisible && _teleprompterText.isNotEmpty)
                Positioned(
                  left: 0, right: 0, bottom: 160,
                  child: GestureDetector(
                    onTap: () {}, // absorb taps
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF14B8A6).withValues(alpha: 0.5), width: 1),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Header bar
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
                            child: Row(children: [
                              const Icon(Icons.subtitles_rounded, color: Color(0xFF14B8A6), size: 15),
                              const SizedBox(width: 6),
                              const Text('Teleprompter', style: TextStyle(color: Color(0xFF14B8A6), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                              const Spacer(),
                              // Speed –
                              GestureDetector(
                                onTap: () => setState(() { _teleprompterSpeed = (_teleprompterSpeed - 10).clamp(10, 150); _startTeleprompterScroll(); }),
                                child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.remove_circle_outline, color: Colors.white54, size: 16)),
                              ),
                              Text('${_teleprompterSpeed.toInt()}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                              GestureDetector(
                                onTap: () => setState(() { _teleprompterSpeed = (_teleprompterSpeed + 10).clamp(10, 150); _startTeleprompterScroll(); }),
                                child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.add_circle_outline, color: Colors.white54, size: 16)),
                              ),
                              // Edit
                              GestureDetector(
                                onTap: () { _teleprompterScrollTimer?.cancel(); _showTeleprompterEditor(); },
                                child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.edit_note_rounded, color: Colors.white54, size: 16)),
                              ),
                              // Close
                              GestureDetector(
                                onTap: () { setState(() => _teleprompterVisible = false); _teleprompterScrollTimer?.cancel(); },
                                child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.close, color: Colors.white54, size: 16)),
                              ),
                            ]),
                          ),
                          // Scrolling text
                          SizedBox(
                            height: 100,
                            child: SingleChildScrollView(
                              controller: _teleprompterScroll,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                              child: Text(
                                _teleprompterText,
                                style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.6, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                        ],
                      ),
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
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _isVideoDisabled
                          ? const Center(
                              child: Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 30),
                            )
                          : RTCVideoView(
                              _webrtcService.localRenderer,
                              mirror: true,
                              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                            ),
                      // Face-guard overlay — shown when user leaves camera
                      if (_faceHidden)
                        ClipRect(
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.72),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(Icons.face_retouching_off_rounded,
                                      color: Color(0xFFF59E0B), size: 26),
                                  SizedBox(height: 5),
                                  Text('Face required',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700)),
                                  SizedBox(height: 2),
                                  Text('Return to camera',
                                      style: TextStyle(
                                          color: Colors.white60, fontSize: 9)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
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
                    color: (_isConnected && _maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0)
                        ? const Color(0xFFEF4444).withValues(alpha: 0.85)
                        : Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (_isConnected && _maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0)
                          ? const Color(0xFFEF4444)
                          : Colors.white12,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: (_isConnected && _maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0)
                              ? Colors.white
                              : (_isConnected ? const Color(0xFF10B981) : Colors.amberAccent),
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
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (_isConnected && _maxAllowedSeconds != null && (_maxAllowedSeconds! - _secondsElapsed) <= 30 && (_maxAllowedSeconds! - _secondsElapsed) > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_maxAllowedSeconds! - _secondsElapsed}s left',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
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
                            final nowDisabled = !_isVideoDisabled;
                            setState(() {
                              _isVideoDisabled = nowDisabled;
                              // Clear face-guard blur when user manually re-enables camera
                              if (!nowDisabled && _faceHidden) _faceHidden = false;
                            });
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

                      // Teleprompter toggle
                      if (!isAudioCall)
                        _buildControlButton(
                          icon: Icons.subtitles_rounded,
                          isActive: _teleprompterVisible,
                          onTap: _toggleTeleprompter,
                        ),

                      // Report Inappropriate / Adult Content
                      _buildControlButton(
                        icon: Icons.shield_outlined,
                        isActive: false,
                        onTap: _showReportViolationSheet,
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
                                ? AppConstants.primary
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
                                      isConsultant ? 'Consultant' : 'Client',
                                      style: TextStyle(
                                        color: isConsultant ? const Color(0xFF5EEAD4) : Colors.white70,
                                        fontSize: 11,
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
