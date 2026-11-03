import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/professional.dart';
import '../../../data/repositories/professional_repository_provider.dart';
import '../../appointments/presentation/appointment_booking_screen.dart';

class ProfessionalDetailsScreen extends StatefulWidget {
  final String professionalId;

  const ProfessionalDetailsScreen({super.key, required this.professionalId});

  @override
  State<ProfessionalDetailsScreen> createState() =>
      _ProfessionalDetailsScreenState();
}

class _ProfessionalDetailsScreenState extends State<ProfessionalDetailsScreen> {
  late Future<Professional?> _professionalFuture;

  @override
  void initState() {
    super.initState();
    _loadProfessional();
  }

  void _loadProfessional() {
    _professionalFuture = ProfessionalRepositoryProvider.create()
        .getProfessionalById(widget.professionalId);
  }

  void _retry() {
    setState(() {
      _loadProfessional();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Professional Profile')),
      body: FutureBuilder<Professional?>(
        future: _professionalFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _buildError();
          }

          final professional = snapshot.data;

          if (professional == null) {
            return const Center(child: Text('Professional profile not found.'));
          }

          return _buildProfile(professional);
        },
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 44, color: Colors.grey),
            const SizedBox(height: 12),
            const Text(
              'Unable to load professional profile.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _retry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  Widget _buildProfile(Professional professional) {
    final isDemo = ProfessionalRepositoryProvider.useDemoData;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
              child: const Icon(
                Icons.person_outline,
                size: 52,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          const SizedBox(height: 16),

          Center(
            child: Text(
              professional.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Color(0xFF173D3A),
              ),
            ),
          ),
          const SizedBox(height: 6),

          Center(
            child: Text(
              professional.speciality,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
            ),
          ),

          if (isDemo) ...[
            const SizedBox(height: 12),
            Center(
              child: Chip(
                label: const Text('Demo profile'),
                avatar: const Icon(Icons.info_outline, size: 17),
                backgroundColor: Colors.orange.shade50,
              ),
            ),
          ],

          const SizedBox(height: 24),

          _infoCard(
            title: 'Professional Information',
            children: [
              _detailRow('Category', professional.category),
              _detailRow('Speciality', professional.speciality),
              _detailRow('Experience', '${professional.experienceYears} years'),
              _detailRow(
                'Availability',
                professional.isAvailable
                    ? 'Available'
                    : 'Currently unavailable',
              ),
              _detailRow(
                'Verification',
                professional.isVerified ? 'Verified' : 'Not verified',
              ),
              if (professional.rating != null)
                _detailRow('Rating', professional.rating!.toStringAsFixed(1)),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'About',
            children: [
              Text(
                professional.bio?.isNotEmpty == true
                    ? professional.bio!
                    : 'No introduction available.',
                style: TextStyle(color: Colors.grey.shade700, height: 1.5),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'Client Reviews',
            children: [
              if (professional.reviews.isEmpty)
                const Text('No reviews available yet.')
              else
                ...professional.reviews.map(_buildReview),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'Qualifications',
            children: [
              if (professional.qualifications.isEmpty)
                const Text('No qualifications available.')
              else
                ...professional.qualifications.map((item) => _bulletItem(item)),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'Languages',
            children: [
              if (professional.languages.isEmpty)
                const Text('No languages listed.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: professional.languages
                      .map((language) => Chip(label: Text(language)))
                      .toList(),
                ),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'Consultation Modes',
            children: [
              if (professional.consultationModes.isEmpty)
                const Text('No consultation modes listed.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: professional.consultationModes
                      .map((mode) => Chip(label: Text(mode)))
                      .toList(),
                ),
            ],
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: professional.isAvailable
                  ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AppointmentBookingScreen(
                            professional: professional,
                          ),
                        ),
                      );
                    }
                  : null,
              icon: const Icon(Icons.calendar_month),
              label: const Text('Book Appointment'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Contact feature will be connected later.'),
                  ),
                );
              },
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Contact Professional'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildReview(ProfessionalReview review) {
    final date = review.createdAt;
    final dateLabel = date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.clientName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.star, color: Colors.amber, size: 17),
              const SizedBox(width: 4),
              Text(review.rating.toStringAsFixed(1)),
            ],
          ),
          if (dateLabel.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              dateLabel,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              review.comment,
              style: TextStyle(color: Colors.grey.shade700, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoCard({required String title, required List<Widget> children}) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(title, style: TextStyle(color: Colors.grey.shade600)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bulletItem(String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline,
            size: 18,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
