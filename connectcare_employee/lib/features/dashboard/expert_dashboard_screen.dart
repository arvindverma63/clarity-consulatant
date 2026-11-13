import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/expert_model.dart';
import '../../core/repositories/expert_repository.dart';
import '../earnings/expert_earnings_screen.dart';
import '../profile/partner_profile_screen.dart';
import '../schedule/manage_slots_screen.dart';
import '../schedule/partner_appointments_screen.dart';
import '../session/expert_session_screen.dart';
import '../session/partner_video_call_screen.dart';
import '../session/partner_voice_call_screen.dart';

class ExpertDashboardScreen extends StatefulWidget {
  const ExpertDashboardScreen({super.key});

  @override
  State createState() => _ExpertDashboardScreenState();
}

class _ExpertDashboardScreenState extends State<ExpertDashboardScreen> {
  int _selectedNavIndex = 0;
  ExpertModel? _expert;
  List _requests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future _loadData() async {
    setState(() => _isLoading = true);
    final profile = await ExpertRepository.fetchProfile();
    final reqs = await ExpertRepository.fetchIncomingRequests();
    if (!mounted) return;
    setState(() {
      _expert = profile;
      _requests = reqs;
      _isLoading = false;
    });
  }

  Future _toggleStatus(bool val) async {
    await ExpertRepository.toggleOnline(val);
    _loadData();
  }

  void _acceptRequest(Map req) {
    final String mode = req['mode'].toString();
    final String patient = req['patient_name'].toString();
    final int rate = int.tryParse(req['rate'].toString()) ?? 10;

    Widget targetScreen;
    if (mode == 'Video') {
      targetScreen = PartnerVideoCallScreen(patientName: patient, ratePerMin: rate);
    } else if (mode == 'Voice') {
      targetScreen = PartnerVoiceCallScreen(patientName: patient, ratePerMin: rate);
    } else {
      targetScreen = ExpertSessionScreen(
        patientName: patient,
        mode: mode,
        ratePerMin: rate,
        initialNote: req['note'].toString(),
      );
    }

    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => targetScreen))
        .then((_) => _loadData());
  }

  void _showRateEditor() {
    if (_expert == null) return;
    final chatCtrl = TextEditingController(text: _expert!.chatRate.toString());
    final voiceCtrl = TextEditingController(text: _expert!.voiceRate.toString());
    final videoCtrl = TextEditingController(text: _expert!.videoRate.toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Set Per-Minute Token Rates',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: chatCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Chat Rate (Tokens/min)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: voiceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Voice Rate (Tokens/min)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: videoCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Video Rate (Tokens/min)'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                await ExpertRepository.updateRates(
                  chatRate: int.tryParse(chatCtrl.text) ?? 2,
                  voiceRate: int.tryParse(voiceCtrl.text) ?? 10,
                  videoRate: int.tryParse(videoCtrl.text) ?? 20,
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                _loadData();
              },
              child: const Text('Save Token Rates'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _expert == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final tabs = [
      _buildHomeTab(_expert!),
      const PartnerAppointmentsScreen(),
      const ExpertEarningsScreen(),
      const PartnerProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: tabs[_selectedNavIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        backgroundColor: AppColors.cardWhite,
        indicatorColor: AppColors.secondaryTeal.withValues(alpha: 0.16),
        onDestinationSelected: (idx) {
          _loadData();
          setState(() => _selectedNavIndex = idx);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded, color: AppColors.secondaryTeal),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded, color: AppColors.secondaryTeal),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded, color: AppColors.secondaryTeal),
            label: 'Earnings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.secondaryTeal),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(ExpertModel exp) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Partner Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Manage Time Slots',
            icon: const Icon(Icons.edit_calendar_rounded, color: AppColors.secondaryTeal),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ManageSlotsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Edit Token Rates',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _showRateEditor,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: exp.isOnline ? AppColors.successGreen : AppColors.borderLight,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.secondaryTeal,
                    child: Text(
                      exp.name.split(' ').last[0],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exp.name,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          exp.isOnline
                              ? '● Online — Receiving Requests'
                              : '● Offline — Hidden from Users',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: exp.isOnline ? AppColors.successGreen : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: exp.isOnline,
                    activeThumbColor: AppColors.successGreen,
                    onChanged: _toggleStatus,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => setState(() => _selectedNavIndex = 2),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.secondaryTeal, AppColors.primaryBlue],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Net Partner Earnings (65% Share)',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${exp.earnedTokens} Tokens (₹${exp.earnedTokens})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Rates: Chat ${exp.chatRate}/m • Voice ${exp.voiceRate}/m • Video ${exp.videoRate}/m',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Incoming Consultation Requests (${_requests.length})',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final req = _requests[index] as Map;
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            req['patient_name'].toString(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.lightBlueBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${req['mode']} • ${req['rate']} Tok/m',
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        req['note'].toString(),
                        style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => setState(() => _requests.removeAt(index)),
                              child: const Text(
                                'Decline',
                                style: TextStyle(color: AppColors.errorRed),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.successGreen,
                              ),
                              onPressed: () => _acceptRequest(req),
                              child: const Text('Accept & Join'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}