import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
import '../services/call_sound_service.dart';
import '../services/call_notification_service.dart';
import '../services/firebase_signaling_service.dart';
import '../widgets/ui.dart';
import 'video_call_screen.dart';

class IncomingCallScreen extends StatefulWidget {
  final CallSessionModel callSession;

  const IncomingCallScreen({super.key, required this.callSession});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    // Play authentic WhatsApp call ringtone on continuous loop
    CallSoundService().playIncomingRingtone();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    CallNotificationService().cancelCallNotification();
    CallSoundService().stopAllSounds();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _acceptCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    // Stop ringtone immediately
    await CallSoundService().stopAllSounds();

    final ok = await ApiService().respondCall(
      roomId: widget.callSession.roomId,
      action: 'accept',
    );

    if (FirebaseSignalingService().isInitialized) {
      await FirebaseSignalingService().answerRoom(
        roomId: widget.callSession.roomId,
        answer: RTCSessionDescription('', 'answer'),
      );
    }

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: widget.callSession.roomId,
            receiverId: widget.callSession.callerId,
            peerName: widget.callSession.peerName ?? 'Consultant',
            peerAvatar: widget.callSession.peerAvatar,
            isCaller: false,
            callType: widget.callSession.callType,
          ),
        ),
      );
    } else {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to connect to consultation call')),
      );
    }
  }

  Future<void> _declineCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    // Stop ringtone immediately
    await CallSoundService().stopAllSounds();

    await Future.wait([
      ApiService().respondCall(
        roomId: widget.callSession.roomId,
        action: 'reject',
      ),
      if (FirebaseSignalingService().isInitialized)
        FirebaseSignalingService().rejectRoom(widget.callSession.roomId),
    ]);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final callerName = widget.callSession.peerName ?? 'Consultant';
    final callerTitle = widget.callSession.peerTitle;
    final isVideo = widget.callSession.callType == 'video';
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppConstants.callBackground,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 56),
              Text(
                isVideo ? 'Incoming video call' : 'Incoming voice call',
                style: textTheme.bodyLarge?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 40),

              // Avatar with a soft pulse
              AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  final pulse = _animController.value;
                  return SizedBox(
                    width: 200,
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 130 + pulse * 60,
                          height: 130 + pulse * 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppConstants.primaryLight.withValues(alpha: (1 - pulse) * 0.18),
                          ),
                        ),
                        child!,
                      ],
                    ),
                  );
                },
                child: AppAvatar(name: callerName, url: widget.callSession.peerAvatar, size: 128),
              ),
              const SizedBox(height: 28),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  callerName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineSmall?.copyWith(color: Colors.white),
                ),
              ),
              if (callerTitle != null && callerTitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    callerTitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(color: Colors.white60),
                  ),
                ),
              ],

              const Spacer(),

              Padding(
                padding: const EdgeInsets.fromLTRB(48, 0, 48, 48),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CallActionButton(
                      icon: Icons.call_end_rounded,
                      label: 'Decline',
                      color: AppConstants.callHangup,
                      onTap: _isProcessing ? null : _declineCall,
                    ),
                    CallActionButton(
                      icon: isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                      label: 'Accept',
                      color: AppConstants.callAccept,
                      onTap: _isProcessing ? null : _acceptCall,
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

/// Large round call control with a caption underneath.
class CallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final double size;

  const CallActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.size = 68,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, color: Colors.white, size: size * 0.45),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
