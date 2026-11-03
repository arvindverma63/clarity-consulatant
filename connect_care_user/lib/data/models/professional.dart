class ProfessionalReview {
  final int id;
  final double rating;
  final String comment;
  final String clientName;
  final DateTime? createdAt;

  const ProfessionalReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.clientName,
    this.createdAt,
  });

  factory ProfessionalReview.fromJson(Map<String, dynamic> json) {
    return ProfessionalReview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      comment: json['comment']?.toString() ?? '',
      clientName: json['client_name']?.toString() ?? 'Client',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class Professional {
  final String id;
  final String name;
  final String category;
  final String speciality;
  final int experienceYears;
  final double? rating;
  final String? bio;
  final List<String> qualifications;
  final List<String> languages;
  final List<String> consultationModes;
  final bool isVerified;
  final bool isAvailable;
  final List<ProfessionalReview> reviews;

  const Professional({
    required this.id,
    required this.name,
    required this.category,
    required this.speciality,
    required this.experienceYears,
    this.rating,
    this.bio,
    this.qualifications = const [],
    this.languages = const [],
    this.consultationModes = const [],
    this.isVerified = false,
    this.isAvailable = false,
    this.reviews = const [],
  });

  factory Professional.fromJson(Map<String, dynamic> json) {
    final rawReviews = json['reviews'];
    return Professional(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      speciality: json['speciality']?.toString() ?? '',
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble(),
      bio: json['bio']?.toString(),
      qualifications: List<String>.from(json['qualifications'] ?? []),
      languages: List<String>.from(json['languages'] ?? []),
      consultationModes: List<String>.from(json['consultationModes'] ?? []),
      isVerified: json['isVerified'] == true,
      isAvailable: json['isAvailable'] == true,
      reviews: rawReviews is List
          ? rawReviews
              .whereType<Map<String, dynamic>>()
              .map(ProfessionalReview.fromJson)
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'speciality': speciality,
      'experienceYears': experienceYears,
      'rating': rating,
      'bio': bio,
      'qualifications': qualifications,
      'languages': languages,
      'consultationModes': consultationModes,
      'isVerified': isVerified,
      'isAvailable': isAvailable,
      'reviews': reviews
          .map((review) => {
                'id': review.id,
                'rating': review.rating,
                'comment': review.comment,
                'client_name': review.clientName,
                'created_at': review.createdAt?.toIso8601String(),
              })
          .toList(),
    };
  }
}
