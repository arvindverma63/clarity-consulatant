import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/appointment_model.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/appointment_repository.dart';
import '../session/chat_screen.dart';
import '../session/video_call_screen.dart';
import '../session/voice_call_screen.dart';

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  List<AppointmentModel> _appointments = <AppointmentModel>[];
  bool _isLoading = true;
  String _selectedTab = 'Upcoming';

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  Future<void> _loadAppointments() async {
    setState(() => _isLoading = true);
    List<AppointmentModel> saved = <AppointmentModel>[];
    try {
      saved = await AppointmentRepository.fetchAppointments();
    } catch (_) {}

    if (!mounted) return;

    if (saved.isEmpty) {
      _appointments = const <AppointmentModel>[
        AppointmentModel(
          id: 'apt_demo_1',
          professionalId: 'pro_1',
          professionalName: 'Dr. Priya Sharma',
          specialty: 'General Physician • MBBS, MD',
          consultationType: 'Video',
          date: 'Today, 13 Nov',
          timeSlot: '08:00 PM',
          tokenRatePerMin: 20,
          status: 'Confirmed',
        ),
        AppointmentModel(
          id: 'apt_demo_2',
          professionalId: 'pro_2',
          professionalName: 'Dr. Rahul Verma',
          specialty: 'Cardiologist • DM Cardiology',
          consultationType: 'Voice',
          date: '10 Nov 2026',
          timeSlot: '05:30 PM',
          tokenRatePerMin: 15,
          status: 'Completed',
        ),
      ];
    } else {
      _appointments = saved;
    }

    setState(() => _isLoading = false);
  }

  ProfessionalModel _buildProfessional(AppointmentModel apt) {
    return ProfessionalModel(
      id: apt.professionalId,
      name: apt.professionalName,
      category: 'Medical',
      specialty: apt.specialty,
      experience: '8 Yrs Exp',
      rating: 4.9,
      chatRate: 2,
      voiceRate: 10,
      videoRate: apt.tokenRatePerMin,
      isOnline: true,
      about: 'Verified ConnectCare Specialist',
    );
  }

  void _openDirectChat(AppointmentModel apt) {
    final ProfessionalModel pro = _buildProfessional(apt);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(professional: pro)),
    );
  }

  void _joinConsultation(AppointmentModel apt) {
    final ProfessionalModel pro = _buildProfessional(apt);

    if (apt.consultationType == 'Chat') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ChatScreen(professional: pro)),
      );
    } else if (apt.consultationType == 'Voice') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => VoiceCallScreen(professional: pro)),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => VideoCallScreen(professional: pro)),
      );
    }
  }

  String _getInitial(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.last.isEmpty) return 'C';
    return parts.last[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final List<AppointmentModel> filtered = _appointments.where((apt) {
      if (_selectedTab == 'Upcoming') {
        return apt.status == 'Confirmed';
      }
      return apt.status != 'Confirmed';
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('My Appointments'),
        leading: Navigator.of(context).canPop()
            ? IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAppointments,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: ['Upcoming', 'Completed'].map((tab) {
                final isSelected = _selectedTab == tab;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Center(child: Text(tab)),
                      selected: isSelected,
                      selectedColor: AppColors.primaryBlue,
                      backgroundColor: AppColors.cardWhite,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedTab = tab),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? Center(
              child: Text(
                'No $_selectedTab appointments',
                style: const TextStyle(color: AppColors.textGrey),
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final apt = filtered[index];
                final isUpcoming = apt.status == 'Confirmed';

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
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppColors.lightBlueBg,
                            child: Text(
                              _getInitial(apt.professionalName),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  apt.professionalName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                Text(
                                  apt.specialty,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isUpcoming
                                  ? AppColors.successGreen
                                  .withValues(alpha: 0.12)
                                  : AppColors.lightBlueBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              apt.status,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isUpcoming
                                    ? AppColors.successGreen
                                    : AppColors.primaryBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(
                          height: 22, color: AppColors.borderLight),
                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 15,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${apt.date} • ${apt.timeSlot}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${apt.consultationType} (${apt.tokenRatePerMin}/m)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.secondaryTeal,
                            ),
                          ),
                        ],
                      ),
                      if (isUpcoming) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            // Direct Chat with Booked Employee
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                  AppColors.primaryBlue,
                                  side: const BorderSide(
                                      color: AppColors.primaryBlue),
                                  minimumSize:
                                  const Size(double.infinity, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () =>
                                    _openDirectChat(apt),
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Chat'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Join Scheduled Session
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  minimumSize:
                                  const Size(double.infinity, 44),
                                ),
                                onPressed: () =>
                                    _joinConsultation(apt),
                                icon: Icon(
                                  apt.consultationType == 'Chat'
                                      ? Icons.chat_rounded
                                      : apt.consultationType == 'Voice'
                                      ? Icons.call_rounded
                                      : Icons.videocam_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                    'Join ${apt.consultationType}'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}