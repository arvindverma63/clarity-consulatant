import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/wallet_repository.dart';
import 'consultation_summary_screen.dart';

class VoiceCallScreen extends StatefulWidget {
  final ProfessionalModel professional;

  const VoiceCallScreen({super.key, required this.professional});

  @override
  State createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _tokensSpent = 0;
  int _walletBalance = 1250;
  bool _isMuted = false;
  bool _isSpeakerOn = true;

  @override
  void initState() {
    super.initState();
    _initCallSession();
  }

  Future _initCallSession() async {
    final bal = await WalletRepository.getBalance();
    if (!mounted) return;
    setState(() {
      _walletBalance = bal;
      // First minute billing on connect
      if (_walletBalance >= widget.professional.voiceRate) {
        _tokensSpent = widget.professional.voiceRate;
        _walletBalance -= widget.professional.voiceRate;
      }
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        if (_elapsedSeconds > 0 && _elapsedSeconds % 60 == 0) {
          if (_walletBalance >= widget.professional.voiceRate) {
            _tokensSpent += widget.professional.voiceRate;
            _walletBalance -= widget.professional.voiceRate;
          } else {
            _endCall();
          }
        }
      });
    });
  }

  Future _endCall() async {
    _timer?.cancel();
    final remaining = await WalletRepository.deductSessionTokens(
      professionalId: widget.professional.id,
      professionalName: widget.professional.name,
      mode: 'Voice',
      tokensDeducted: _tokensSpent,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConsultationSummaryScreen(
          professional: widget.professional,
          mode: 'Voice Call',
          durationSeconds: _elapsedSeconds,
          tokensSpent: _tokensSpent,
          remainingBalance: remaining,
        ),
      ),
    );
  }

  String get _timerFormatted {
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
              // Top Token & Rate Pill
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
                      '${widget.professional.voiceRate} Tokens/min',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.toll_rounded, color: Colors.amber, size: 16),
                        const SizedBox(width: 5),
                        Text(
                          '$_walletBalance left',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Center Avatar & Live Duration
              Column(
                children: [
                  CircleAvatar(
                    radius: 56,
                    backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.25),
                    child: CircleAvatar(
                      radius: 46,
                      backgroundColor: AppColors.primaryBlue,
                      child: Text(
                        widget.professional.name.split(' ').last[0],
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
                    widget.professional.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.professional.specialty,
                    style: const TextStyle(color: Colors.white60, fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '● Connected  $_timerFormatted',
                      style: const TextStyle(
                        color: AppColors.successGreen,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom Call Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _controlBtn(
                    icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    label: _isMuted ? 'Unmute' : 'Mute',
                    isActive: _isMuted,
                    onTap: () => setState(() => _isMuted = !_isMuted),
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
                  _controlBtn(
                    icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
                    label: 'Speaker',
                    isActive: _isSpeakerOn,
                    onTap: () => setState(() => _isSpeakerOn = !_isSpeakerOn),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controlBtn({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            height: 56,
            width: 56,
            decoration: BoxDecoration(
              color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isActive ? const Color(0xFF0F172A) : Colors.white,
              size: 26,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}