import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';

class ManageSlotsScreen extends StatefulWidget {
  const ManageSlotsScreen({super.key});

  @override
  State createState() => _ManageSlotsScreenState();
}

class _ManageSlotsScreenState extends State<ManageSlotsScreen> {
  final _allSlots = const [
    '09:00 AM',
    '10:30 AM',
    '12:00 PM',
    '02:00 PM',
    '04:30 PM',
    '06:00 PM',
    '07:30 PM',
    '09:00 PM',
  ];

  List _activeSlots = [
    '10:30 AM',
    '02:00 PM',
    '07:30 PM',
    '09:00 PM',
  ];

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  Future _loadSlots() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('exp_active_slots');
    if (saved != null && mounted) {
      setState(() => _activeSlots = List.from(saved));
    }
  }

  Future _saveSlots() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'exp_active_slots',
      _activeSlots.map((e) => e.toString()).toList(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Availability slots updated!'),
        backgroundColor: AppColors.successGreen,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Manage Time Slots'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Your Available Consultation Slots',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark),
            ),
            const SizedBox(height: 6),
            const Text(
              'Users will only see and book the active green slots below.',
              style: TextStyle(fontSize: 13, color: AppColors.textGrey),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.builder(
                itemCount: _allSlots.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 2.6,
                ),
                itemBuilder: (context, index) {
                  final slot = _allSlots[index];
                  final isActive = _activeSlots.contains(slot);
                  return InkWell(
                    onTap: () {
                      setState(() {
                        if (isActive) {
                          _activeSlots.remove(slot);
                        } else {
                          _activeSlots.add(slot);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.successGreen.withValues(alpha: 0.14)
                            : AppColors.cardWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive ? AppColors.successGreen : AppColors.borderLight,
                          width: isActive ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isActive ? Icons.check_circle_rounded : Icons.access_time_rounded,
                            size: 18,
                            color: isActive ? AppColors.successGreen : AppColors.textGrey,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            slot,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isActive ? AppColors.successGreen : AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondaryTeal),
              onPressed: _saveSlots,
              child: const Text('Save Availability Schedule'),
            ),
          ],
        ),
      ),
    );
  }
}