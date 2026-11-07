import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';
import '../services/firebase_signaling_service.dart';
import '../screens/incoming_call_screen.dart';
import '../screens/video_call_screen.dart';
import 'ui.dart';

class WhatsAppCallNotificationOverlay {
  static final WhatsAppCallNotificationOverlay _instance = WhatsAppCallNotificationOverlay._internal();
  factory WhatsAppCallNotificationOverlay() => _instance;
  WhatsAppCallNotificationOverlay._internal();

  OverlayEntry? _overlayEntry;
  Timer? _autoDismissTimer;
  bool _isShowing = false;
  CallSessionModel? _currentSession;

  bool get isShowing => _isShowing;

  void show({
    required BuildContext context,
    required CallSessionModel callSession,
  }) {
    if (_isShowing && _currentSession?.roomId == callSession.roomId) return;
    dismiss();

    _currentSession = callSession;
    _isShowing = true;

    // 1. Play authentic WhatsApp call ringtone immediately
    CallSoundService().playIncomingRingtone();

    // 2. Insert WhatsApp heads-up banner on overlay
    final overlay = Overlay.of(context);
    _overlayEntry = OverlayEntry(
      builder: (ctx) => _WhatsAppCallBannerWidget(
        callSession: callSession,
        onAccept: () => _handleAccept(context, callSession),
        onDecline: () => _handleDecline(callSession),
        onTapBanner: () => _handleTapBanner(context, callSession),
      ),
    );

    overlay.insert(_overlayEntry!);

    // Auto-dismiss after 45 seconds if unanswered
    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(const Duration(seconds: 45), () {
      dismiss();
    });
  }

  Future<void> _handleAccept(BuildContext context, CallSessionModel callSession) async {
    dismiss();
    await CallSoundService().stopAllSounds();

    // Notify backend & Firebase
    await Future.wait([
      ApiService().respondCall(roomId: callSession.roomId, action: 'accept'),
      if (FirebaseSignalingService().isInitialized)
        FirebaseSignalingService().answerRoom(
          roomId: callSession.roomId,
          answer: RTCSessionDescription('', 'answer'),
        ),
    ]);

    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: callSession.roomId,
            receiverId: callSession.callerId,
            peerName: callSession.peerName ?? 'Consultant',
            peerAvatar: callSession.peerAvatar,
            isCaller: false,
            callType: callSession.callType,
          ),
        ),
      );
    }
  }

  Future<void> _handleDecline(CallSessionModel callSession) async {
    dismiss();
    await CallSoundService().stopAllSounds();

    await Future.wait([
      ApiService().respondCall(roomId: callSession.roomId, action: 'reject'),
      if (FirebaseSignalingService().isInitialized)
        FirebaseSignalingService().rejectRoom(callSession.roomId),
    ]);
  }

  void _handleTapBanner(BuildContext context, CallSessionModel callSession) {
    dismiss(stopSound: false); // Keep playing ringtone on full-screen incoming call UI
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IncomingCallScreen(callSession: callSession),
      ),
    );
  }

  void dismiss({bool stopSound = true}) {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (_overlayEntry != null) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
    _isShowing = false;
    _currentSession = null;
    if (stopSound) {
      CallNotificationService().cancelCallNotification();
      CallSoundService().stopAllSounds();
    }
  }
}

class _WhatsAppCallBannerWidget extends StatefulWidget {
  final CallSessionModel callSession;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onTapBanner;

  const _WhatsAppCallBannerWidget({
    required this.callSession,
    required this.onAccept,
    required this.onDecline,
    required this.onTapBanner,
  });

  @override
  State<_WhatsAppCallBannerWidget> createState() => _WhatsAppCallBannerWidgetState();
}

class _WhatsAppCallBannerWidgetState extends State<_WhatsAppCallBannerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<Offset> _slideAnim;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack));

    _pulseAnim = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut),
    );

    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final callerName = widget.callSession.peerName ?? 'Incoming call';
    final isVideo = widget.callSession.callType == 'video';

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: SlideTransition(
            position: _slideAnim,
            child: Material(
              color: AppConstants.callBackground,
              elevation: 8,
              shadowColor: Colors.black54,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: widget.onTapBanner,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      ScaleTransition(
                        scale: _pulseAnim,
                        child: AppAvatar(name: callerName, url: widget.callSession.peerAvatar, size: 46),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              callerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isVideo ? 'Incoming video call' : 'Incoming voice call',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _RoundAction(
                        icon: Icons.call_end_rounded,
                        color: AppConstants.callHangup,
                        tooltip: 'Decline',
                        onTap: widget.onDecline,
                      ),
                      const SizedBox(width: 10),
                      _RoundAction(
                        icon: isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                        color: AppConstants.callAccept,
                        tooltip: 'Accept',
                        onTap: widget.onAccept,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;

  const _RoundAction({required this.icon, required this.color, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Icon(icon, color: Colors.white, size: 22)),
        ),
      ),
    );
  }
}