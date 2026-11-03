import '../models/professional.dart';

abstract class ProfessionalRepository {
  Future<ProfessionalPage> getProfessionals({
    String? category,
    String? searchQuery,
    required int page,
    required int pageSize,
  });

  Future<Professional?> getProfessionalById(String id);
}

class ProfessionalPage {
  final List<Professional> professionals;
  final int currentPage;
  final int pageSize;
  final bool hasMore;

  const ProfessionalPage({
    required this.professionals,
    required this.currentPage,
    required this.pageSize,
    required this.hasMore,
  });
}
