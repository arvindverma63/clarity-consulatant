class ExpertModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String category;
  final String specialty;
  final String experience;
  final String registrationNumber;
  final bool isKycVerified;
  final bool isOnline;
  final int chatRate;
  final int voiceRate;
  final int videoRate;
  final int earnedTokens;

  const ExpertModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.category,
    required this.specialty,
    required this.experience,
    required this.registrationNumber,
    this.isKycVerified = true,
    this.isOnline = true,
    this.chatRate = 3,
    this.voiceRate = 12,
    this.videoRate = 25,
    this.earnedTokens = 4850,
  });

  factory ExpertModel.fromJson(Map json) {
    return ExpertModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      category: (json['category'] ?? 'Medical').toString(),
      specialty: (json['specialty'] ?? '').toString(),
      experience: (json['experience'] ?? '').toString(),
      registrationNumber: (json['registration_number'] ?? '').toString(),
      isKycVerified: json['is_kyc_verified'] == true,
      isOnline: json['is_online'] == true,
      chatRate: int.tryParse((json['chat_rate'] ?? 3).toString()) ?? 3,
      voiceRate: int.tryParse((json['voice_rate'] ?? 12).toString()) ?? 12,
      videoRate: int.tryParse((json['video_rate'] ?? 25).toString()) ?? 25,
      earnedTokens: int.tryParse((json['earned_tokens'] ?? 0).toString()) ?? 0,
    );
  }

  Map toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'category': category,
      'specialty': specialty,
      'experience': experience,
      'registration_number': registrationNumber,
      'is_kyc_verified': isKycVerified,
      'is_online': isOnline,
      'chat_rate': chatRate,
      'voice_rate': voiceRate,
      'video_rate': videoRate,
      'earned_tokens': earnedTokens,
    };
  }
}