import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/wallet_repository.dart';
import '../../core/services/api_service.dart';
import '../../core/services/webrtc_call_manager.dart';
import 'consultation_summary_screen.dart';

class VideoCallScreen extends StatefulWidget {
  final ProfessionalModel professional;

  const VideoCallScreen({super.key, required this.professional});

  @override
  State createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final WebRtcCallManager _rtcManager = WebRtcCallManager();
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _tokensSpent = 0;
  int _walletBalance = 1250;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _remoteConnected = false;
  String _roomId = '';
  String _callStatusText = 'Starting camera...';

  @override
  void initState() {
    super.initState();
    _initLiveVideoCall();
  }

  Future _initLiveVideoCall() async {
    await _rtcManager.initRenderers();
    final bal = await WalletRepository.getBalance();
    if (mounted) setState(() => _walletBalance = bal);

    try {
      final res = await ApiService.post(ApiEndpoints.initiateCall, {
        'receiver_id': int.tryParse(widget.professional.id) ?? widget.professional.id,
        'call_type': 'video',
      });
      if (res is Map && res['room_id'] != null) {
        _roomId = res['room_id'].toString();
      }
    } catch (_) {}

    if (_roomId.isEmpty) {
      _roomId = 'room_${DateTime.now().millisecondsSinceEpoch}';
    }

    if (mounted) {
      setState(() => _callStatusText = 'Ringing ${widget.professional.name}...');
    }

    await _rtcManager.startCall(
      roomId: _roomId,
      isVideo: true,
      isCaller: true,
      onRemoteStream: () {
        if (mounted) {
          setState(() {
            _remoteConnected = true;
            _callStatusText = 'Connected';
          });
        }
      },
    );

    if (!mounted) return;
    setState(() {
      if (_walletBalance >= widget.professional.videoRate) {
        _tokensSpent = widget.professional.videoRate;
        _walletBalance -= widget.professional.videoRate;
      }
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        if (_elapsedSeconds > 0 && _elapsedSeconds % 60 == 0) {
          if (_walletBalance >= widget.professional.videoRate) {
            _tokensSpent += widget.professional.videoRate;
            _walletBalance -= widget.professional.videoRate;
          } else {
            _endVideoCall();
          }
        }
      });
    });
  }

  Future _endVideoCall() async {
    _timer?.cancel();
    await _rtcManager.dispose();

    if (_roomId.isNotEmpty) {
      try {
        await ApiService.post(ApiEndpoints.endCall, {'room_id': _roomId});
      } catch (_) {}
    }

    final remaining = await WalletRepository.deductSessionTokens(
      professionalId: widget.professional.id,
      professionalName: widget.professional.name,
      mode: 'Video',
      tokensDeducted: _tokensSpent,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConsultationSummaryScreen(
          professional: widget.professional,
          mode: 'Video Call',
          durationSeconds: _elapsedSeconds,
          tokensSpent: _tokensSpent,
          remainingBalance: remaining,
        ),
      ),
    );
  }

  String get _timerText {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rtcManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1120),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _remoteConnected
                  ? RTCVideoView(
                _rtcManager.remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
                  : Container(
                color: const Color(0xFF0F172A),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 52,
                      backgroundColor: AppColors.primaryBlue,
                      child: Text(
                        widget.professional.name.split(' ').last[0],
                        style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.professional.name,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(_callStatusText, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      children: [
                        const Icon(Icons.fiber_manual_record, color: AppColors.errorRed, size: 14),
                        const SizedBox(width: 6),
                        Text(_timerText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      '$_walletBalance Tokens (${widget.professional.videoRate}/m)',
                      style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 115,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 150,
                  width: 110,
                  color: const Color(0xFF1E293B),
                  child: _isCameraOff
                      ? const Center(child: Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 32))
                      : RTCVideoView(
                    _rtcManager.localRenderer,
                    mirror: true,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 24,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(30)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() => _isMuted = !_isMuted);
                        _rtcManager.toggleMute(_isMuted);
                      },
                      icon: Icon(_isMuted ? Icons.mic_off_rounded : Icons.mic_rounded, color: _isMuted ? AppColors.errorRed : Colors.white, size: 26),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() => _isCameraOff = !_isCameraOff);
                        _rtcManager.toggleCamera(_isCameraOff);
                      },
                      icon: Icon(_isCameraOff ? Icons.videocam_off_rounded : Icons.videocam_rounded, color: _isCameraOff ? AppColors.errorRed : Colors.white, size: 26),
                    ),
                    IconButton(
                      onPressed: () => _rtcManager.switchCamera(),
                      icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white, size: 26),
                    ),
                    GestureDetector(
                      onTap: _endVideoCall,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: const BoxDecoration(color: AppColors.errorRed, shape: BoxShape.circle),
                        child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 26),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}