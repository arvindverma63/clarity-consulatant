import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/expert_model.dart';

class EditPartnerProfileScreen extends StatefulWidget {
  final ExpertModel expert;

  const EditPartnerProfileScreen({super.key, required this.expert});

  @override
  State createState() => _EditPartnerProfileScreenState();
}

class _EditPartnerProfileScreenState extends State<EditPartnerProfileScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _specCtrl;
  late TextEditingController _expCtrl;
  late TextEditingController _regCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.expert.name);
    _specCtrl = TextEditingController(text: widget.expert.specialty);
    _expCtrl = TextEditingController(text: widget.expert.experience);
    _regCtrl = TextEditingController(text: widget.expert.registrationNumber);
  }

  Future _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('exp_name', _nameCtrl.text.trim());
    await prefs.setString('exp_specialty', _specCtrl.text.trim());
    await prefs.setString('exp_experience', _expCtrl.text.trim());
    await prefs.setString('exp_reg_no', _regCtrl.text.trim());

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Partner profile updated!'),
        backgroundColor: AppColors.successGreen,
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _specCtrl.dispose();
    _expCtrl.dispose();
    _regCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Edit Partner Profile'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Full Name', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(controller: _nameCtrl),
            const SizedBox(height: 16),
            const Text('Qualification & Specialty', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(controller: _specCtrl),
            const SizedBox(height: 16),
            const Text('Experience', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(controller: _expCtrl),
            const SizedBox(height: 16),
            const Text('Council / License Registration No.', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextField(controller: _regCtrl),
            const SizedBox(height: 26),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
              onPressed: _save,
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}