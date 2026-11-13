class ProfessionalModel {
  final String id;
  final String name;
  final String category;
  final String specialty;
  final String experience;
  final double rating;
  final int chatRate;
  final int voiceRate;
  final int videoRate;
  final bool isOnline;
  final String about;

  const ProfessionalModel({
    required this.id,
    required this.name,
    required this.category,
    required this.specialty,
    required this.experience,
    required this.rating,
    required this.chatRate,
    required this.voiceRate,
    required this.videoRate,
    required this.isOnline,
    required this.about,
  });

  factory ProfessionalModel.fromJson(Map<String, dynamic> json) {
    return ProfessionalModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? 'Medical').toString(),
      specialty: (json['specialty'] ?? '').toString(),
      experience: (json['experience'] ?? '').toString(),
      rating: double.tryParse((json['rating'] ?? 4.8).toString()) ?? 4.8,
      chatRate: int.tryParse((json['chat_rate'] ?? 2).toString()) ?? 2,
      voiceRate: int.tryParse((json['voice_rate'] ?? 10).toString()) ?? 10,
      videoRate: int.tryParse((json['video_rate'] ?? 20).toString()) ?? 20,
      isOnline: json['is_online'] == true || json['is_online'] == 1,
      about: (json['about'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'specialty': specialty,
      'experience': experience,
      'rating': rating,
      'chat_rate': chatRate,
      'voice_rate': voiceRate,
      'video_rate': videoRate,
      'is_online': isOnline,
      'about': about,
    };
  }
}