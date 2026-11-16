import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Google sign-in on the phone. The ID token is sent to our server, which checks it with Google.
/// On Android the client ID comes from google-services.json (Google sign-in enabled in Firebase).
class GoogleAuth {
  /// Web Client ID from Firebase / Google Cloud credentials (client_type: 3).
  static const String serverClientId =
      '423755670572-j33e8rkt0th7n9dbr8oo105urobimjap.apps.googleusercontent.com';

  static Future<void>? _init;

  static Future<void> _ensureInitialized() {
    return _init ??= GoogleSignIn.instance.initialize(
      serverClientId: serverClientId,
    ).catchError((Object e) {
      _init = null; // allow another try, e.g. after a network error
      throw e;
    });
  }

  /// Shows Google's account picker. Returns (idToken, error); both are null when the user cancelled.
  static Future<(String?, String?)> signIn() async {
    try {
      await _ensureInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) return (null, 'Google did not return a sign-in. Please try again.');
      return (token, null);
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in error: ${e.code} ${e.description}');
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          final desc = (e.description ?? '').trim();
          if (desc.isNotEmpty && desc.toLowerCase() != 'canceled' && desc.toLowerCase() != 'user canceled') {
            return (null, 'Google sign-in: $desc');
          }
          return (null, null);
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return (null, 'Google sign-in isn\'t set up for this app yet (${e.description ?? e.code.name}).');
        default:
          return (null, 'Google sign-in failed: ${e.description ?? e.code.name}');
      }
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      return (null, 'Google sign-in failed: $e');
    }
  }

  /// Forgets the chosen Google account, so the picker shows again next time.
  static Future<void> signOut() async {
    if (_init == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
