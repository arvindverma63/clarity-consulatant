import 'package:flutter/foundation.dart';
import 'api_service.dart';

/// The consultant's availability (online = clients can call). Shared by the
/// dashboard and the drawer so both always show the same state.
class PresenceService {
  static final PresenceService _instance = PresenceService._internal();
  factory PresenceService() => _instance;
  PresenceService._internal();

  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(ApiService().currentUser?.isOnline ?? false);
  final ValueNotifier<bool> isUpdating = ValueNotifier<bool>(false);

  void syncFromUser() {
    final user = ApiService().currentUser;
    if (user != null) isOnline.value = user.isOnline;
  }

  /// Returns false if the server rejected the change (the switch is reverted).
  Future<bool> setOnline(bool value) async {
    if (isUpdating.value) return false;
    final previous = isOnline.value;
    isOnline.value = value;
    isUpdating.value = true;
    try {
      final ok = await ApiService().updateOnlineStatus(value);
      if (!ok) isOnline.value = previous;
      return ok;
    } catch (_) {
      isOnline.value = previous;
      return false;
    } finally {
      isUpdating.value = false;
    }
  }
}
