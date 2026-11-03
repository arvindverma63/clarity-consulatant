import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/professional.dart';

class AppointmentConfirmationScreen extends StatelessWidget {
  final Professional professional;
  final DateTime appointmentDate;
  final String appointmentTime;
  final String consultationMode;
  final String reason;

  const AppointmentConfirmationScreen({
    super.key,
    required this.professional,
    required this.appointmentDate,
    required this.appointmentTime,
    required this.consultationMode,
    required this.reason,
  });

  @override
  Widget build(BuildContext context) {
    final date =
        '${appointmentDate.day}/${appointmentDate.month}/${appointmentDate.year}';

    return Scaffold(
      appBar: AppBar(title: const Text('Appointment Confirmation')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 20),
            Icon(Icons.event_available, size: 76, color: AppTheme.primaryColor),
            const SizedBox(height: 16),
            const Text(
              'Review Your Appointment',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _detail('Professional', professional.name),
                    _detail('Speciality', professional.speciality),
                    _detail('Date', date),
                    _detail('Time', appointmentTime),
                    _detail('Consultation', consultationMode),
                    if (reason.isNotEmpty) _detail('Your Note', reason),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            const Text(
              'This is a demo preview. No real appointment has '
              'been booked or time slot reserved.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),

            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                ),
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: const Text('Demo Complete'),
                        content: const Text(
                          'Your appointment details have been '
                          'prepared. Real booking will work after '
                          'backend integration.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                              Navigator.pop(context);
                              Navigator.pop(context);
                            },
                            child: const Text('Done'),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text('Confirm Demo Appointment'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
