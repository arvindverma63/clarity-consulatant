import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/professional.dart';
import 'appointment_confirmation_screen.dart';

class AppointmentBookingScreen extends StatefulWidget {
  final Professional professional;

  const AppointmentBookingScreen({super.key, required this.professional});

  @override
  State<AppointmentBookingScreen> createState() =>
      _AppointmentBookingScreenState();
}

class _AppointmentBookingScreenState extends State<AppointmentBookingScreen> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));

  String? _selectedTime;
  String? _selectedMode;

  final TextEditingController _reasonController = TextEditingController();

  final List<String> _timeSlots = [
    '09:00 AM',
    '10:00 AM',
    '11:00 AM',
    '12:00 PM',
    '02:00 PM',
    '03:00 PM',
    '04:00 PM',
    '05:00 PM',
  ];

  List<String> get _modes {
    final modes = widget.professional.consultationModes;
    return modes.isEmpty ? ['Online', 'In-person'] : modes;
  }

  @override
  void initState() {
    super.initState();

    if (_modes.isNotEmpty) {
      _selectedMode = _modes.first;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _continue() {
    if (_selectedTime == null || _selectedMode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a time and consultation mode.'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AppointmentConfirmationScreen(
          professional: widget.professional,
          appointmentDate: _selectedDate,
          appointmentTime: _selectedTime!,
          consultationMode: _selectedMode!,
          reason: _reasonController.text.trim(),
        ),
      ),
    );
  }

  Widget _buildConsultationModes() {
    return RadioGroup<String>(
      groupValue: _selectedMode,
      onChanged: (value) {
        setState(() {
          _selectedMode = value;
        });
      },
      child: Column(
        children: _modes.map((mode) {
          return RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            title: Text(mode),
            value: mode,
            activeColor: AppTheme.primaryColor,
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Book Appointment')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Book a session with', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 6),

            Text(
              widget.professional.name,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),

            Text(widget.professional.speciality),

            const SizedBox(height: 24),

            const Text(
              'Select Date',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_month),
              label: Text(
                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(16),
                alignment: Alignment.centerLeft,
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Available Time Slots',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _timeSlots.map((slot) {
                final selected = _selectedTime == slot;

                return ChoiceChip(
                  label: Text(slot),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _selectedTime = slot;
                    });
                  },
                  selectedColor: AppTheme.primaryColor.withValues(alpha: 0.15),
                  side: BorderSide(
                    color: selected
                        ? AppTheme.primaryColor
                        : Colors.grey.shade300,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            const Text(
              'Consultation Mode',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            _buildConsultationModes(),

            const SizedBox(height: 16),

            const Text(
              'What would you like help with? (Optional)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: _reasonController,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Briefly describe what you need help with...',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _continue,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                ),
                child: const Text(
                  'Continue to Confirmation',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
