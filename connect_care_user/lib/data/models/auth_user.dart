class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatar,
    this.title,
    this.category,
  });
  final int id;
  final String name;
  final String email;
  final String role;
  final String? avatar;
  final String? title;
  final String? category;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name']?.toString() ?? 'ConnectCare User',
        email: json['email']?.toString() ?? '',
        role: json['role']?.toString() ?? 'client',
        avatar: json['avatar']?.toString(),
        title: json['title']?.toString(),
        category: json['category']?.toString(),
      );
}
