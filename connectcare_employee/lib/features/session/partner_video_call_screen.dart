import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';
import '../../core/services/webrtc_call_manager.dart';
import 'create_prescription_screen.dart';

class PartnerVideoCallScreen extends StatefulWidget {
  final String patientName;
  final int ratePerMin;
  final String roomId;

  const PartnerVideoCallScreen({
    super.key,
    required this.patientName,
    required this.ratePerMin,
    this.roomId = '',
  });

  @override
  State createState() => _PartnerVideoCallScreenState();
}

class _PartnerVideoCallScreenState extends State<PartnerVideoCallScreen> {
  final WebRtcCallManager _rtcManager = WebRtcCallManager();
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _netEarned = 0;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _remoteConnected = false;

  int get _partnerPerMin => (widget.ratePerMin * 0.65).round();

  @override
  void initState() {
    super.initState();
    _initPartnerStream();
  }

  Future _initPartnerStream() async {
    await _rtcManager.initRenderers();
    final activeRoom = widget.roomId.isNotEmpty
        ? widget.roomId
        : 'room_${DateTime.now().millisecondsSinceEpoch}';

    await _rtcManager.startCall(
      roomId: activeRoom,
      isVideo: true,
      isCaller: false,
      onRemoteStream: () {
        if (mounted) setState(() => _remoteConnected = true);
      },
    );

    if (!mounted) return;
    setState(() => _netEarned = _partnerPerMin);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        if (_elapsedSeconds > 0 && _elapsedSeconds % 60 == 0) {
          _netEarned += _partnerPerMin;
        }
      });
    });
  }

  Future _endConsultation() async {
    _timer?.cancel();
    await _rtcManager.dispose();

    if (widget.roomId.isNotEmpty) {
      try {
        await ApiService.post(ApiEndpoints.endCall, {'room_id': widget.roomId});
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final prev = prefs.getInt('exp_earned_tokens') ?? 0;
    await prefs.setInt('exp_earned_tokens', prev + _netEarned);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CreatePrescriptionScreen(
          patientName: widget.patientName,
          sessionMode: 'Video Call',
          earnedTokens: _netEarned,
          roomId: widget.roomId,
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
                      backgroundColor: AppColors.secondaryTeal,
                      child: Text(
                        widget.patientName[0].toUpperCase(),
                        style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.patientName,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text('Connecting Live Video Stream...', style: TextStyle(color: Colors.white60, fontSize: 13)),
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
                      'Earned: ₹$_netEarned (+₹$_partnerPerMin/m)',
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
                      onTap: _endConsultation,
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