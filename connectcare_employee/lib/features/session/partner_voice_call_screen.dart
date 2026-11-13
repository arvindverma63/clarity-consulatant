import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import 'create_prescription_screen.dart';

class PartnerVoiceCallScreen extends StatefulWidget {
  final String patientName;
  final int ratePerMin;

  const PartnerVoiceCallScreen({
    super.key,
    required this.patientName,
    required this.ratePerMin,
  });

  @override
  State createState() => _PartnerVoiceCallScreenState();
}

class _PartnerVoiceCallScreenState extends State<PartnerVoiceCallScreen> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _grossTokens = 0;
  bool _isMuted = false;
  bool _isSpeakerOn = true;

  int get _netPartnerTokens => (_grossTokens * 0.65).round();

  @override
  void initState() {
    super.initState();
    _grossTokens = widget.ratePerMin;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        if (_elapsedSeconds > 0 && _elapsedSeconds % 60 == 0) {
          _grossTokens += widget.ratePerMin;
        }
      });
    });
  }

  Future _endCall() async {
    _timer?.cancel();
    final earned = _netPartnerTokens;
    final prefs = await SharedPreferences.getInstance();
    final prev = prefs.getInt('exp_earned_tokens') ?? 4850;
    await prefs.setInt('exp_earned_tokens', prev + earned);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CreatePrescriptionScreen(
          patientName: widget.patientName,
          sessionMode: 'Voice Call',
          earnedTokens: earned,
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Rate: ${widget.ratePerMin} Tok/min',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryTeal.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '+$_netPartnerTokens Tok Earned',
                      style: const TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  CircleAvatar(
                    radius: 56,
                    backgroundColor: AppColors.secondaryTeal.withValues(alpha: 0.25),
                    child: CircleAvatar(
                      radius: 46,
                      backgroundColor: AppColors.secondaryTeal,
                      child: Text(
                        widget.patientName[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.patientName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '● Connected  $_timerText',
                      style: const TextStyle(
                        color: AppColors.successGreen,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    iconSize: 32,
                    color: _isMuted ? AppColors.errorRed : Colors.white,
                    icon: Icon(_isMuted ? Icons.mic_off_rounded : Icons.mic_rounded),
                    onPressed: () => setState(() => _isMuted = !_isMuted),
                  ),
                  GestureDetector(
                    onTap: _endCall,
                    child: Container(
                      height: 68,
                      width: 68,
                      decoration: const BoxDecoration(
                        color: AppColors.errorRed,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 32),
                    ),
                  ),
                  IconButton(
                    iconSize: 32,
                    color: _isSpeakerOn ? AppColors.secondaryTeal : Colors.white,
                    icon: Icon(_isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded),
                    onPressed: () => setState(() => _isSpeakerOn = !_isSpeakerOn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}