class UserModel {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String address;
  final String avatarUrl;
  final int tokenBalance;

  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    this.address = '',
    this.avatarUrl = '',
    this.tokenBalance = 1250,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      avatarUrl: (json['avatar_url'] ?? '').toString(),
      tokenBalance: int.tryParse((json['token_balance'] ?? 0).toString()) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'address': address,
      'avatar_url': avatarUrl,
      'token_balance': tokenBalance,
    };
  }
}