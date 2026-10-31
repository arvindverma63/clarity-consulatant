import 'package:flutter/material.dart';
import '../constants.dart';
import '../models/call_session_model.dart';
import '../services/api_service.dart';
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
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _acceptCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final ok = await ApiService().respondCall(
      roomId: widget.callSession.roomId,
      action: 'accept',
    );

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            roomId: widget.callSession.roomId,
            receiverId: widget.callSession.callerId,
            peerName: widget.callSession.peerName ?? 'Caller',
            peerAvatar: widget.callSession.peerAvatar,
            isCaller: false,
          ),
        ),
      );
    } else {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to connect to call session')),
      );
    }
  }

  Future<void> _declineCall() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    await ApiService().respondCall(
      roomId: widget.callSession.roomId,
      action: 'reject',
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final callerName = widget.callSession.peerName ?? 'Client';
    final callerTitle = widget.callSession.peerTitle ?? 'Incoming Consultation Request';
    final isVideo = widget.callSession.callType == 'video';

    return WillPopScope(
      onWillPop: () async => false, // Prevent accidental dismissal without choice
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 50),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isVideo ? Icons.videocam : Icons.call,
                      size: 16,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isVideo ? 'Incoming Video Consultation' : 'Incoming Voice Consultation',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),

              // Pulsing avatar ring
              AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  return Container(
                    padding: EdgeInsets.all(16 + (_animController.value * 12)),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppConstants.primaryLight.withOpacity(0.15 - (_animController.value * 0.1)),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppConstants.primaryLight.withOpacity(0.2),
                      ),
                      child: CircleAvatar(
                        radius: 64,
                        backgroundImage: widget.callSession.peerAvatar != null
                            ? NetworkImage(widget.callSession.peerAvatar!)
                            : null,
                        child: widget.callSession.peerAvatar == null
                            ? const Icon(Icons.person, size: 64, color: Colors.white)
                            : null,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),

              Text(
                callerName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                callerTitle,
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
              const SizedBox(height: 12),
              const Text(
                'Ringing...',
                style: TextStyle(
                  color: AppConstants.primaryLight,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),

              const Spacer(),

              // Action Buttons: Decline and Accept
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 30),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Decline Button
                    Column(
                      children: [
                        FloatingActionButton(
                          heroTag: 'decline_call',
                          backgroundColor: AppConstants.callHangupColor,
                          onPressed: _isProcessing ? null : _declineCall,
                          child: const Icon(Icons.call_end, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 8),
                        const Text('Decline', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),

                    // Accept Button
                    Column(
                      children: [
                        FloatingActionButton(
                          heroTag: 'accept_call',
                          backgroundColor: AppConstants.callAcceptColor,
                          onPressed: _isProcessing ? null : _acceptCall,
                          child: const Icon(Icons.call, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 8),
                        const Text('Accept', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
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
