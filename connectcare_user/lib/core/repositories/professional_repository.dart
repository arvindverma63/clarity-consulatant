import '../constants/api_endpoints.dart';
import '../models/professional_model.dart';
import '../services/api_service.dart';

class ProfessionalRepository {
  static Future<List<ProfessionalModel>> fetchProfessionals({
    String category = 'All',
    String query = '',
  }) async {
    if (!ApiService.useMockData) {
      final uri = '${ApiService.useMockData ? '' : ApiEndpoints.professionals}?category=$category&q=$query';
      final response = await ApiService.get(uri);
      final List rawList = response['data'] ?? [];
      return rawList.map((e) => ProfessionalModel.fromJson(e)).toList();
    }

    // Mock data until server endpoints are switched on
    await Future.delayed(const Duration(milliseconds: 250));
    const mockList = [
      ProfessionalModel(
        id: 'pro_1',
        name: 'Dr. Priya Sharma',
        category: 'Medical',
        specialty: 'General Physician • MBBS, MD',
        experience: '8 Yrs Exp',
        rating: 4.9,
        chatRate: 2,
        voiceRate: 10,
        videoRate: 20,
        isOnline: true,
        about: 'Experienced general physician specializing in preventive care and lifestyle consultations.',
      ),
      ProfessionalModel(
        id: 'pro_2',
        name: 'Dr. Rahul Verma',
        category: 'Medical',
        specialty: 'Cardiologist • DM Cardiology',
        experience: '12 Yrs Exp',
        rating: 4.8,
        chatRate: 5,
        voiceRate: 15,
        videoRate: 30,
        isOnline: true,
        about: 'Senior heart specialist with 12+ years of clinical experience in cardiac diagnostics.',
      ),
      ProfessionalModel(
        id: 'pro_3',
        name: 'Dr. Neha Singh',
        category: 'Medical',
        specialty: 'Dermatologist • MD Skin',
        experience: '6 Yrs Exp',
        rating: 4.7,
        chatRate: 3,
        voiceRate: 12,
        videoRate: 25,
        isOnline: false,
        about: 'Skin and hair care specialist offering personalized treatment plans and follow-ups.',
      ),
      ProfessionalModel(
        id: 'pro_4',
        name: 'Prof. Amit Tiwari',
        category: 'Tutor',
        specialty: 'Mathematics & Physics Mentor',
        experience: '10 Yrs Exp',
        rating: 4.9,
        chatRate: 2,
        voiceRate: 8,
        videoRate: 15,
        isOnline: true,
        about: '1-on-1 doubt solving, exam strategy, and personalized study notes for students.',
      ),
    ];

    return mockList.where((pro) {
      final matchesCat = category == 'All' || pro.category == category;
      final matchesQuery = query.isEmpty ||
          pro.name.toLowerCase().contains(query.toLowerCase()) ||
          pro.specialty.toLowerCase().contains(query.toLowerCase());
      return matchesCat && matchesQuery;
    }).toList();
  }
}