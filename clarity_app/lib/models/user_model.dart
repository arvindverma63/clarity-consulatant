class UserModel {
  final int id;
  final String name;
  final String email;
  final String role; // 'client' or 'consultant'
  final String? avatar;
  final String? title;
  final String? category;
  final String? bio;
  final double hourlyRate;
  final double rating;
  final int reviewsCount;
  final bool isOnline;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatar,
    this.title,
    this.category,
    this.bio,
    this.hourlyRate = 50.0,
    this.rating = 5.0,
    this.reviewsCount = 0,
    this.isOnline = true,
  });

  bool get isConsultant => role == 'consultant';

  bool get isGuest => email.endsWith('@guest.clarity.app');

  /// Phone number for OTP users, "Guest" for guests, otherwise the email.
  String get contactLabel {
    if (isGuest) return 'Guest';
    const phoneSuffix = '@phone.clarity.app';
    if (email.endsWith(phoneSuffix)) {
      return '+${email.substring(0, email.length - phoneSuffix.length)}';
    }
    return email;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'client',
      avatar: json['avatar']?.toString(),
      title: json['title']?.toString(),
      category: json['category']?.toString(),
      bio: json['bio']?.toString(),
      hourlyRate: double.tryParse(json['hourly_rate']?.toString() ?? '50.0') ?? 50.0,
      rating: double.tryParse(json['rating']?.toString() ?? '5.0') ?? 5.0,
      reviewsCount: int.tryParse(json['reviews_count']?.toString() ?? '0') ?? 0,
      isOnline: (json['is_online'] == 1 || json['is_online'] == '1' || json['is_online'] == true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'avatar': avatar,
      'title': title,
      'category': category,
      'bio': bio,
      'hourly_rate': hourlyRate,
      'rating': rating,
      'reviews_count': reviewsCount,
      'is_online': isOnline ? 1 : 0,
    };
  }
}
