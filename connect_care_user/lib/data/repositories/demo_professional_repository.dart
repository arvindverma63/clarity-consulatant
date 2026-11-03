import '../models/professional.dart';
import 'professional_repository.dart';

class DemoProfessionalRepository implements ProfessionalRepository {
  final List<Professional> _professionals = const [
    Professional(
      id: 'demo-001',
      name: 'Dr. Rahul Sharma',
      category: 'Doctors',
      speciality: 'General Physician',
      experienceYears: 8,
      rating: 4.8,
      bio: 'Demo professional profile.',
      qualifications: ['MBBS'],
      languages: ['Hindi', 'English'],
      consultationModes: ['Online', 'In-person'],
      isVerified: false,
      isAvailable: true,
    ),
    Professional(
      id: 'demo-002',
      name: 'Dr. Priya Verma',
      category: 'Doctors',
      speciality: 'Dermatologist',
      experienceYears: 6,
      rating: 4.9,
      bio: 'Demo professional profile.',
      qualifications: ['MBBS', 'MD Dermatology'],
      languages: ['Hindi', 'English'],
      consultationModes: ['Online', 'In-person'],
      isVerified: false,
      isAvailable: true,
    ),
    Professional(
      id: 'demo-003',
      name: 'Amit Kumar',
      category: 'Teachers',
      speciality: 'Mathematics Teacher',
      experienceYears: 5,
      rating: 4.7,
      bio: 'Demo professional profile.',
      qualifications: ['B.Ed', 'M.Sc Mathematics'],
      languages: ['Hindi', 'English'],
      consultationModes: ['Online'],
      isVerified: false,
      isAvailable: true,
    ),
    Professional(
      id: 'demo-004',
      name: 'Neha Singh',
      category: 'Therapists',
      speciality: 'Speech Therapist',
      experienceYears: 7,
      rating: 4.8,
      bio: 'Demo professional profile.',
      qualifications: ['Speech Therapy'],
      languages: ['Hindi', 'English'],
      consultationModes: ['Online', 'In-person'],
      isVerified: false,
      isAvailable: false,
    ),
    Professional(
      id: 'demo-005',
      name: 'Anjali Gupta',
      category: 'Counsellors',
      speciality: 'Career Counsellor',
      experienceYears: 4,
      rating: 4.6,
      bio: 'Demo professional profile.',
      qualifications: ['Career Counselling'],
      languages: ['Hindi', 'English'],
      consultationModes: ['Online'],
      isVerified: false,
      isAvailable: true,
    ),
  ];

  @override
  Future<ProfessionalPage> getProfessionals({
    String? category,
    String? searchQuery,
    required int page,
    required int pageSize,
  }) async {
    final query = searchQuery?.trim().toLowerCase() ?? '';

    final filtered = _professionals.where((professional) {
      final matchesCategory =
          category == null ||
          category == 'All' ||
          professional.category.toLowerCase() == category.toLowerCase();

      final matchesSearch =
          query.isEmpty ||
          professional.name.toLowerCase().contains(query) ||
          professional.speciality.toLowerCase().contains(query);

      return matchesCategory && matchesSearch;
    }).toList();

    final safePage = page < 1 ? 1 : page;
    final safePageSize = pageSize < 1 ? 10 : pageSize;

    final start = (safePage - 1) * safePageSize;
    final end = (start + safePageSize).clamp(0, filtered.length).toInt();

    final results = start >= filtered.length
        ? <Professional>[]
        : filtered.sublist(start, end);

    return ProfessionalPage(
      professionals: results,
      currentPage: safePage,
      pageSize: safePageSize,
      hasMore: end < filtered.length,
    );
  }

  @override
  Future<Professional?> getProfessionalById(String id) async {
    for (final professional in _professionals) {
      if (professional.id == id) {
        return professional;
      }
    }

    return null;
  }
}
