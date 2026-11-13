import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';

class CreatePrescriptionScreen extends StatefulWidget {
  final String patientName;
  final String sessionMode;
  final int earnedTokens;
  final String roomId;

  const CreatePrescriptionScreen({
    super.key,
    required this.patientName,
    required this.sessionMode,
    required this.earnedTokens,
    this.roomId = '',
  });

  @override
  State createState() => _CreatePrescriptionScreenState();
}

class _CreatePrescriptionScreenState extends State<CreatePrescriptionScreen> {
  final _titleCtrl = TextEditingController();
  final _summaryCtrl = TextEditingController();
  String _docType = 'Prescription';
  bool _isSending = false;

  Future _submitReport() async {
    if (_titleCtrl.text.trim().isEmpty || _summaryCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter title and instructions/notes')),
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      await ApiService.post(ApiEndpoints.sendMessage, {
        'room_id': widget.roomId.isNotEmpty
            ? widget.roomId
            : 'report_${DateTime.now().millisecondsSinceEpoch}',
        'message': '[$_docType] ${_titleCtrl.text.trim()}: ${_summaryCtrl.text.trim()}',
        'call_type': widget.sessionMode.toLowerCase().contains('video') ? 'video' : 'audio',
      });
    } catch (_) {}

    if (!mounted) return;
    setState(() => _isSending = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$_docType archived for ${widget.patientName}! (+₹${widget.earnedTokens} credited)'),
        backgroundColor: AppColors.successGreen,
      ),
    );

    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _summaryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Session Summary & Report'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.successGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.toll_rounded, color: AppColors.successGreen, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.sessionMode} with ${widget.patientName} Ended',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          'Your 65% Net Earning: +₹${widget.earnedTokens}',
                          style: const TextStyle(
                            color: AppColors.successGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Document Type',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: ['Prescription', 'Study Notes', 'Advisory Summary'].map((type) {
                final selected = _docType == type;
                return ChoiceChip(
                  label: Text(type),
                  selected: selected,
                  selectedColor: AppColors.primaryBlue,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textDark,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _docType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            const Text(
              'Diagnosis / Topic Title',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                hintText: 'e.g. Consultation Summary / Action Plan',
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Guidance / Notes / Prescription',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _summaryCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Write clear instructions or recommendations...',
              ),
            ),
            const SizedBox(height: 26),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
              onPressed: _isSending ? null : _submitReport,
              icon: const Icon(Icons.send_rounded),
              label: _isSending
                  ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
                  : const Text('Save Transcript & Finish'),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Skip & Return to Dashboard'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}