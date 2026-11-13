import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../auth/expert_login_screen.dart';

class PartnerOnboardingScreen extends StatefulWidget {
  const PartnerOnboardingScreen({super.key});

  @override
  State createState() => _PartnerOnboardingScreenState();
}

class _PartnerOnboardingScreenState extends State<PartnerOnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final _slides = const [
    {
      'icon': Icons.schedule_rounded,
      'title': 'Flexible Consultation Hours',
      'desc': 'Go Online or Offline anytime with one tap and manage your own daily appointment slots.',
    },
    {
      'icon': Icons.video_camera_front_rounded,
      'title': 'HD Video, Voice & Chat',
      'desc': 'Consult patients and students seamlessly and share digital prescriptions or study notes.',
    },
    {
      'icon': Icons.account_balance_wallet_rounded,
      'title': 'Transparent 65% Partner Share',
      'desc': 'Set your own per-minute token rates and withdraw earnings directly to your UPI or bank account.',
    },
  ];

  void _next() {
    if (_currentPage == 2) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ExpertLoginScreen()),
      );
    } else {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const ExpertLoginScreen()),
              );
            },
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 64,
                          backgroundColor: AppColors.secondaryTeal.withValues(alpha: 0.14),
                          child: Icon(
                            slide['icon'] as IconData,
                            size: 64,
                            color: AppColors.secondaryTeal,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          slide['title'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide['desc'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textGrey,
                            height: 1.5,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 8,
                    width: _currentPage == i ? 24 : 8,
                    decoration: BoxDecoration(
                      color: _currentPage == i
                          ? AppColors.secondaryTeal
                          : AppColors.borderLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
                onPressed: _next,
                child: Text(_currentPage == 2 ? 'Get Started as Partner' : 'Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}