import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import 'create_prescription_screen.dart';

class ExpertSessionScreen extends StatefulWidget {
  final String patientName;
  final String mode;
  final int ratePerMin;
  final String initialNote;

  const ExpertSessionScreen({
    super.key,
    required this.patientName,
    required this.mode,
    required this.ratePerMin,
    required this.initialNote,
  });

  @override
  State createState() => _ExpertSessionScreenState();
}

class _ExpertSessionScreenState extends State<ExpertSessionScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final List _messages = [];
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _grossTokens = 0;

  int get _netPartnerTokens => (_grossTokens * 0.65).round();

  @override
  void initState() {
    super.initState();
    _messages.add({
      'sender': 'patient',
      'text': widget.initialNote,
      'time': 'Just now',
    });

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

  void _sendReply() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _messages.add({
        'sender': 'expert',
        'text': text,
        'time': TimeOfDay.now().format(context),
      });
    });
    _msgCtrl.clear();
  }

  Future _endSession() async {
    _timer?.cancel();
    final earned = _netPartnerTokens;

    final prefs = await SharedPreferences.getInstance();
    final prevEarned = prefs.getInt('exp_earned_tokens') ?? 4850;
    await prefs.setInt('exp_earned_tokens', prevEarned + earned);

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CreatePrescriptionScreen(
          patientName: widget.patientName,
          sessionMode: widget.mode,
          earnedTokens: earned,
        ),
      ),
    );
  }

  String get _formattedTimer {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _msgCtrl.dispose();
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
          onPressed: _endSession,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.patientName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.mode} • $_formattedTimer • +$_netPartnerTokens Tok earned',
              style: const TextStyle(fontSize: 11, color: AppColors.successGreen, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.errorRed,
                minimumSize: const Size(82, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _endSession,
              child: const Text('End', style: TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.mode != 'Chat')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              color: const Color(0xFF0F172A),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.secondaryTeal,
                    child: Text(
                      widget.patientName[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Live ${widget.mode} Consultation Active',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rate: ${widget.ratePerMin} Tok/min (Your 65% Share: +$_netPartnerTokens Tok)',
                    style: const TextStyle(color: Colors.amber, fontSize: 12),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isExpert = msg['sender'] == 'expert';
                return Align(
                  alignment: isExpert ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                    decoration: BoxDecoration(
                      color: isExpert ? AppColors.secondaryTeal : AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: isExpert ? null : Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          msg['text'].toString(),
                          style: TextStyle(
                            color: isExpert ? Colors.white : AppColors.textDark,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg['time'].toString(),
                          style: TextStyle(
                            fontSize: 10,
                            color: isExpert ? Colors.white70 : AppColors.textGrey,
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
              color: AppColors.cardWhite,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Write advice or reply...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (_) => _sendReply(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.secondaryTeal,
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      onPressed: _sendReply,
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