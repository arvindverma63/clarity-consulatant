import 'package:supabase_flutter/supabase_flutter.dart';

class PhoneAuthService {
  static final SupabaseClient _client = Supabase.instance.client;

  static String formatPhone(String number) => '+91$number';

  static Future<void> sendOtp({
    required String phone,
    required bool shouldCreateUser,
    String? displayName,
  }) async {
    await _client.auth.signInWithOtp(
      phone: phone,
      shouldCreateUser: shouldCreateUser,
      data: displayName == null ? null : {'display_name': displayName.trim()},
    );
  }

  static Future<String?> verifyOtp({
    required String phone,
    required String token,
    String? displayName,
  }) async {
    final response = await _client.auth.verifyOTP(
      phone: phone,
      token: token,
      type: OtpType.sms,
    );

    final user = response.user;
    final session = response.session;

    if (user == null || session == null) {
      throw Exception('OTP verification failed. Please try again.');
    }

    if (displayName != null && displayName.trim().isNotEmpty) {
      await _client
          .from('profiles')
          .update({'display_name': displayName.trim()})
          .eq('id', user.id);
    }

    final profile = await _client
        .from('profiles')
        .select('display_name')
        .eq('id', user.id)
        .maybeSingle();

    return profile?['display_name'] as String? ??
        displayName ??
        user.userMetadata?['display_name'] as String?;
  }
}
