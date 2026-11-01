import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';
import '../services/firebase_signaling_service.dart';
import '../screens/incoming_call_screen.dart';
import '../screens/video_call_screen.dart';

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
    final callerName = widget.callSession.peerName ?? 'Incoming Caller';
    final isVideo = widget.callSession.callType == 'video';

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: SlideTransition(
            position: _slideAnim,
            child: Material(
              color: Colors.transparent,
              child: GestureDetector(
                onTap: widget.onTapBanner,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2C34), // WhatsApp Dark Theme Card
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFF25D366).withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: const Color(0xFF25D366).withValues(alpha: 0.15),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Caller Avatar with WhatsApp Badge
                      Stack(
                        children: [
                          ScaleTransition(
                            scale: _pulseAnim,
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF25D366), width: 2),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(25),
                                child: widget.callSession.peerAvatar != null &&
                                        widget.callSession.peerAvatar!.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: widget.callSession.peerAvatar!,
                                        fit: BoxFit.cover,
                                        errorWidget: (context, url, error) => _buildFallbackAvatar(callerName),
                                      )
                                    : _buildFallbackAvatar(callerName),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0xFF25D366),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                                size: 10,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),

                      // Caller Details
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              callerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF25D366),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isVideo ? 'WhatsApp Video Call' : 'WhatsApp Voice Call',
                                  style: const TextStyle(
                                    color: Color(0xFF25D366),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // WhatsApp Action Buttons (Decline / Accept)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Decline
                          GestureDetector(
                            onTap: widget.onDecline,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEA4335), // Red Decline
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x55EA4335),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.call_end_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Accept
                          GestureDetector(
                            onTap: widget.onAccept,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: Color(0xFF25D366), // WhatsApp Green
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x6625D366),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildFallbackAvatar(String name) {
    return Container(
      color: const Color(0xFF128C7E),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'C',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
    );
  }
}
