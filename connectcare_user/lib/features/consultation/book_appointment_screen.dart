import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/appointment_repository.dart';

class BookAppointmentScreen extends StatefulWidget {
  final ProfessionalModel professional;

  const BookAppointmentScreen({super.key, required this.professional});

  @override
  State createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  String _selectedDate = 'Tomorrow, 13 Nov';
  String _selectedSlot = '10:30 AM';
  String _selectedMode = 'Video';
  bool _isBooking = false;

  final _dates = const [
    'Today, 12 Nov',
    'Tomorrow, 13 Nov',
    'Sat, 14 Nov',
    'Sun, 15 Nov',
  ];

  final _slots = const [
    '09:00 AM',
    '10:30 AM',
    '12:00 PM',
    '02:00 PM',
    '04:30 PM',
    '07:30 PM',
  ];

  Future _confirmBooking() async {
    setState(() => _isBooking = true);

    await AppointmentRepository.bookAppointment(
      professionalId: widget.professional.id,
      professionalName: widget.professional.name,
      specialty: widget.professional.specialty,
      date: _selectedDate,
      slot: _selectedSlot,
      mode: _selectedMode,
    );

    if (!mounted) return;
    setState(() => _isBooking = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Appointment booked with ${widget.professional.name} on $_selectedDate at $_selectedSlot!',
        ),
        backgroundColor: AppColors.successGreen,
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Book Appointment'),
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
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.lightBlueBg,
                    child: Text(
                      widget.professional.name.split(' ').last[0],
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.professional.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.professional.specialty,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textGrey,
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
              'Select Consultation Mode',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              children: ['Chat', 'Voice', 'Video'].map((mode) {
                final selected = _selectedMode == mode;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Center(child: Text(mode)),
                      selected: selected,
                      selectedColor: AppColors.primaryBlue,
                      backgroundColor: AppColors.cardWhite,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppColors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedMode = mode),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            const Text(
              'Select Date',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _dates.map((d) {
                final selected = _selectedDate == d;
                return ChoiceChip(
                  label: Text(d),
                  selected: selected,
                  selectedColor: AppColors.primaryBlue,
                  backgroundColor: AppColors.cardWhite,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textDark,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _selectedDate = d),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            const Text(
              'Available Time Slots',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _slots.map((slot) {
                final selected = _selectedSlot == slot;
                return ChoiceChip(
                  label: Text(slot),
                  selected: selected,
                  selectedColor: AppColors.secondaryTeal,
                  backgroundColor: AppColors.cardWhite,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textDark,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => setState(() => _selectedSlot = slot),
                );
              }).toList(),
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: _isBooking ? null : _confirmBooking,
              child: _isBooking
                  ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
                  : const Text('Confirm Appointment'),
            ),
          ],
        ),
      ),
    );
  }
}