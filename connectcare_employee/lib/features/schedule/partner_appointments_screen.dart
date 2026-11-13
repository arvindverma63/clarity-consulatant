import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../session/expert_session_screen.dart';
import 'manage_slots_screen.dart';

class PartnerAppointmentsScreen extends StatefulWidget {
  const PartnerAppointmentsScreen({super.key});

  @override
  State createState() => _PartnerAppointmentsScreenState();
}

class _PartnerAppointmentsScreenState extends State<PartnerAppointmentsScreen> {
  String _tab = 'Upcoming';

  final _appointments = const [
    {
      'patient': 'Vishnu Maurya',
      'mode': 'Video',
      'rate': 20,
      'date': 'Today, 12 Nov',
      'slot': '07:30 PM',
      'note': 'General health checkup & seasonal fever review.',
      'status': 'Upcoming',
    },
    {
      'patient': 'Rohan Singh',
      'mode': 'Voice',
      'rate': 10,
      'date': 'Tomorrow, 13 Nov',
      'slot': '10:30 AM',
      'note': 'Follow-up consultation on blood pressure log.',
      'status': 'Upcoming',
    },
    {
      'patient': 'Neha Gupta',
      'mode': 'Chat',
      'rate': 2,
      'date': '10 Nov 2026',
      'slot': '04:30 PM',
      'note': 'Diet & Vitamin supplement guidance.',
      'status': 'Completed',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _appointments.where((a) => a['status'] == _tab).toList();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Scheduled Appointments'),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ManageSlotsScreen()),
              );
            },
            icon: const Icon(Icons.edit_calendar_rounded, size: 18),
            label: const Text('Slots'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: ['Upcoming', 'Completed'].map((t) {
                final selected = _tab == t;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Center(child: Text(t)),
                      selected: selected,
                      selectedColor: AppColors.secondaryTeal,
                      backgroundColor: AppColors.cardWhite,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppColors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _tab = t),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = filtered[index];
                final isUpcoming = item['status'] == 'Upcoming';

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
                            item['patient'].toString(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.lightBlueBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${item['mode']} • ${item['rate']} Tok/m',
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
                        '${item['date']} at ${item['slot']}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryTeal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['note'].toString(),
                        style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
                      ),
                      if (isUpcoming) ...[
                        const SizedBox(height: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.secondaryTeal,
                            minimumSize: const Size(double.infinity, 42),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ExpertSessionScreen(
                                  patientName: item['patient'].toString(),
                                  mode: item['mode'].toString(),
                                  ratePerMin: item['rate'] as int,
                                  initialNote: item['note'].toString(),
                                ),
                              ),
                            );
                          },
                          child: const Text('Start Scheduled Session'),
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