import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/wallet_repository.dart';
import 'consultation_summary_screen.dart';
import 'video_call_screen.dart';
import 'voice_call_screen.dart';

class ChatScreen extends StatefulWidget {
  final ProfessionalModel professional;

  const ChatScreen({super.key, required this.professional});

  @override
  State createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final List _messages = [];
  Timer? _billingTimer;
  int _elapsedSeconds = 0;
  int _tokensSpent = 0;
  int _walletBalance = 1250;

  @override
  void initState() {
    super.initState();
    _messages.add({
      'sender': 'expert',
      'text': 'Hello! I am ${widget.professional.name}. How can I help you today?',
      'time': 'Now',
    });
    _startChatBilling();
  }

  Future _startChatBilling() async {
    final bal = await WalletRepository.getBalance();
    if (!mounted) return;
    setState(() {
      _walletBalance = bal;
      if (_walletBalance >= widget.professional.chatRate) {
        _tokensSpent = widget.professional.chatRate;
        _walletBalance -= widget.professional.chatRate;
      }
    });

    _billingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
        if (_elapsedSeconds > 0 && _elapsedSeconds % 60 == 0) {
          if (_walletBalance >= widget.professional.chatRate) {
            _tokensSpent += widget.professional.chatRate;
            _walletBalance -= widget.professional.chatRate;
          } else {
            _endChatSession();
          }
        }
      });
    });
  }

  void _sendMessage() {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({
        'sender': 'user',
        'text': text,
        'time': TimeOfDay.now().format(context),
      });
    });
    _msgController.clear();

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'sender': 'expert',
          'text': 'Thank you for sharing those details. Let me review and guide you step-by-step.',
          'time': TimeOfDay.now().format(context),
        });
      });
    });
  }

  Future _endChatSession() async {
    _billingTimer?.cancel();
    final remaining = await WalletRepository.deductSessionTokens(
      professionalId: widget.professional.id,
      professionalName: widget.professional.name,
      mode: 'Chat',
      tokensDeducted: _tokensSpent,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConsultationSummaryScreen(
          professional: widget.professional,
          mode: 'Chat Consultation',
          durationSeconds: _elapsedSeconds,
          tokensSpent: _tokensSpent,
          remainingBalance: remaining,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _billingTimer?.cancel();
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: _endChatSession,
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.lightBlueBg,
              child: Text(
                widget.professional.name.split(' ').last[0],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.professional.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Bal: $_walletBalance Tok (${widget.professional.chatRate}/m)',
                    style: const TextStyle(fontSize: 11, color: AppColors.successGreen),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Switch to Voice Call',
            icon: const Icon(Icons.call_rounded, color: AppColors.primaryBlue),
            onPressed: () {
              _billingTimer?.cancel();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => VoiceCallScreen(professional: widget.professional),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Switch to Video Call',
            icon: const Icon(Icons.videocam_rounded, color: AppColors.primaryBlue),
            onPressed: () {
              _billingTimer?.cancel();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => VideoCallScreen(professional: widget.professional),
                ),
              );
            },
          ),
          TextButton(
            onPressed: _endChatSession,
            child: const Text(
              'End',
              style: TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index] as Map;
                final isUser = msg['sender'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    decoration: BoxDecoration(
                      color: isUser ? AppColors.primaryBlue : AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: isUser ? null : Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          msg['text'].toString(),
                          style: TextStyle(
                            color: isUser ? Colors.white : AppColors.textDark,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg['time'].toString(),
                          style: TextStyle(
                            fontSize: 10,
                            color: isUser ? Colors.white70 : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(
                color: AppColors.cardWhite,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.attach_file_rounded, color: AppColors.textGrey),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Report/Image attachment ready')),
                      );
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: const InputDecoration(
                        hintText: 'Type your message...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.primaryBlue,
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}