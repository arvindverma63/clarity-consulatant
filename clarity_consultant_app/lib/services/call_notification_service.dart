import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'call_sound_service.dart';
import '../models/call_session_model.dart';
import '../models/chat_models.dart';
import '../screens/chat_screen.dart';
import '../screens/incoming_call_screen.dart';
import '../screens/video_call_screen.dart';
import '../screens/notifications_screen.dart';
import '../widgets/whatsapp_call_notification_overlay.dart';
import 'posts_service.dart';
import 'chat_service.dart';
import 'api_service.dart';
import 'firebase_signaling_service.dart';

/// Handles notification action buttons (Decline) while app is in background.
/// Must be top-level and @pragma('vm:entry-point') for flutter_local_notifications.
@pragma('vm:entry-point')
void onBackgroundNotificationAction(NotificationResponse response) {
  if (response.actionId == 'decline' && response.payload != null) {
    try {
      final data = jsonDecode(response.payload!) as Map<String, dynamic>;
      final roomId = (data['room_id'] ?? '') as String;
      if (roomId.isNotEmpty) {
        FirebaseFirestore.instance
            .collection('call_rooms')
            .doc(roomId)
            .update({'status': 'rejected'}).catchError((_) {});
      }
    } catch (_) {}
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  final data = message.data;
  if (data['type'] == 'chat_message') return;

  final roomId = data['room_id'] ?? '';
  if ((roomId as String).isEmpty) return;

  final callType = data['call_type'] ?? 'video';
  final callerName = data['caller_name'] ?? 'Ank Talks Call';
  final payload = jsonEncode({
    'room_id': roomId,
    'caller_name': callerName,
    'caller_avatar': data['caller_avatar'] ?? '',
    'caller_title': data['caller_title'] ?? '',
    'call_type': callType,
  });

  // The background isolate has no initialized FlutterLocalNotificationsPlugin — init inline.
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    onDidReceiveBackgroundNotificationResponse: onBackgroundNotificationAction,
  );

  final androidPlugin = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.createNotificationChannel(AndroidNotificationChannel(
    'clarity_incoming_calls',
    'Incoming Video Calls',
    importance: Importance.max,
    sound: const RawResourceAndroidNotificationSound('whatsapp_ringtone'),
    playSound: true,
    enableVibration: true,
    vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
  ));

  await plugin.show(
    id: 8888,
    title: '📞 Incoming ${(callType as String).toUpperCase()} Call',
    body: '$callerName is calling you on Ank Talks...',
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'clarity_incoming_calls',
        'Incoming Video Calls',
        importance: Importance.max,
        priority: Priority.max,
        fullScreenIntent: true,
        category: AndroidNotificationCategory.call,
        sound: const RawResourceAndroidNotificationSound('whatsapp_ringtone'),
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
        ongoing: true,
        autoCancel: false,
        actions: const [
          AndroidNotificationAction('accept', 'Accept Call', showsUserInterface: true, cancelNotification: true),
          AndroidNotificationAction('decline', 'Decline', showsUserInterface: false, cancelNotification: true),
        ],
      ),
    ),
    payload: payload,
  );
}

class CallNotificationService {
  static final CallNotificationService _instance = CallNotificationService._internal();
  factory CallNotificationService() => _instance;
  CallNotificationService._internal();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const int notificationId = 8888;
  static const String channelId = 'clarity_incoming_calls';
  static const String channelName = 'Incoming Video Calls';
  static const String messagesChannelId = 'clarity_messages';

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  bool _isInCall = false;
  bool get isInCall => _isInCall;

  NotificationResponse? _pendingLaunchResponse;
  NotificationResponse? get pendingLaunchResponse => _pendingLaunchResponse;

  void consumePendingLaunchResponse() {
    _pendingLaunchResponse = null;
  }

  void setCallActive(bool active) {
    _isInCall = active;
    if (active) {
      cancelCallNotification();
      WhatsAppCallNotificationOverlay().dismiss();
    }
  }

  void handleNotificationResponse(NotificationResponse response) {
    _onNotificationTapped(response);
  }

  Future<void> init() async {
    if (_isInitialized) return;

    // 1. Initialize Flutter Local Notifications
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings =
        InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
      onDidReceiveBackgroundNotificationResponse: onBackgroundNotificationAction,
    );

    // 2. Create High-Priority Notification Channel on Android
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'High-priority heads-up notifications for incoming consultation calls',
          importance: Importance.max,
          sound: const RawResourceAndroidNotificationSound('whatsapp_ringtone'),
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          messagesChannelId,
          'Messages',
          description: 'New chat messages from consultants and clients',
          importance: Importance.high,
        ),
      );
      await androidPlugin.requestNotificationsPermission();
    }

    // 3. Initialize Firebase Cloud Messaging
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        announcement: true,
        badge: true,
        carPlay: false,
        criticalAlert: true,
        provisional: false,
        sound: true,
      );

      // Register device FCM token in Firestore for current user
      final token = await messaging.getToken();
      if (token != null) {
        await saveDeviceToken(token);
      }

      messaging.onTokenRefresh.listen((newToken) {
        saveDeviceToken(newToken);
      });

      // Foreground Message Handler
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final data = message.data;
        if (data['type'] == 'chat_message') {
          _onChatPushInForeground(data, message.notification);
          return;
        }
        if (data['type'] == 'thread_activity') {
          _onThreadPushInForeground(data, message.notification);
          return;
        }
        if (data['type'] == 'incoming_call' || data['room_id'] != null) {
          showIncomingCallNotification(
            roomId: data['room_id'] ?? '',
            callerName: data['caller_name'] ?? 'Ank Talks Call',
            callerAvatar: data['caller_avatar'],
            callerTitle: data['caller_title'],
            callType: data['call_type'] ?? 'video',
          );
        }
      });

      // Message Opened App Handler (when user taps push notification while app is in background/closed)
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _routeFromData(message.data);
      });

      // App opened from a closed state by tapping a chat or thread push.
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        // Wait for the first screen so the navigator exists.
        Future.delayed(const Duration(seconds: 2), () => _routeFromData(initialMessage.data));
      }
    } catch (e) {
      debugPrint('ℹ Firebase Messaging init error (non-fatal): $e');
    }

    // Check if app was launched by tapping an action on a local notification (killed state)
    try {
      final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true && launchDetails?.notificationResponse != null) {
        _pendingLaunchResponse = launchDetails!.notificationResponse;
        if (_pendingLaunchResponse?.actionId == 'accept') {
          // Immediately flag call active & stop ringtone to suppress duplicate prompts while app boots
          _isInCall = true;
          CallSoundService().stopAllSounds();
          cancelCallNotification();
        }
      }
    } catch (_) {}

    _isInitialized = true;
  }

  /// Save the FCM token to Firestore so callers can push to this user
  Future<void> saveDeviceToken(String token) async {
    final user = ApiService().currentUser;
    if (user != null && user.id > 0) {
      try {
        await FirebaseFirestore.instance.collection('users').doc('${user.id}').set({
          'user_id': user.id,
          'name': user.name,
          'fcm_token': token,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).catchError((e) {
          debugPrint('Firestore save token notice: $e');
        });
        await ApiService().updateDeviceToken(token);
        debugPrint('✓ Saved FCM token to Firestore and Backend for consultant ${user.id}');
      } catch (e) {
        debugPrint('Warning saving FCM token: $e');
      }
    }
  }

  /// Displays high-priority system heads-up notification with sound, full screen intent & actions
  Future<void> showIncomingCallNotification({
    required String roomId,
    required String callerName,
    String? callerAvatar,
    String? callerTitle,
    String callType = 'video',
  }) async {
    if (_isInCall) return;
    final payloadData = jsonEncode({
      'room_id': roomId,
      'caller_name': callerName,
      'caller_avatar': callerAvatar ?? '',
      'caller_title': callerTitle ?? '',
      'call_type': callType,
    });

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'High-priority heads-up notifications for incoming consultation calls',
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.call,
      sound: const RawResourceAndroidNotificationSound('whatsapp_ringtone'),
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
      ongoing: true,
      autoCancel: false,
      actions: const [
        AndroidNotificationAction(
          'accept',
          'Accept Call',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'decline',
          'Decline',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      id: notificationId,
      title: '📞 Incoming ${callType.toUpperCase()} Call',
      body: '$callerName is calling you on Ank Talks...',
      notificationDetails: notificationDetails,
      payload: payloadData,
    );

    // Also play audio ringtone
    await CallSoundService().playIncomingRingtone();
  }

  /// Cancels active incoming call notification and stops ringtones
  Future<void> cancelCallNotification() async {
    await _localNotifications.cancel(id: notificationId);
    await CallSoundService().stopAllSounds();
  }

  // ---------------------------------------------------------------------------
  // Chat
  // ---------------------------------------------------------------------------

  /// Chat push while the app is open: refresh the open chat, or show a notification.
  Future<void> _onChatPushInForeground(Map<String, dynamic> data, RemoteNotification? n) async {
    final convId = int.tryParse('${data['conversation_id']}') ?? 0;
    if (convId <= 0) return;
    final chat = ChatService();
    chat.notifyIncoming(convId);
    chat.conversations(); // refresh unread badge
    if (chat.activeConversationId == convId) return;

    await _localNotifications.show(
      id: 9000 + convId % 1000,
      title: n?.title ?? data['sender_name'] ?? 'New message',
      body: n?.body ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          messagesChannelId,
          'Messages',
          channelDescription: 'New chat messages from consultants and clients',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
        ),
      ),
      payload: jsonEncode({...data, 'type': 'chat_message'}),
    );
  }

  void _openChatFromData(Map<String, dynamic> data) {
    final convId = int.tryParse('${data['conversation_id']}') ?? 0;
    if (convId <= 0) return;
    if (ChatService().activeConversationId == convId) return;
    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversationId: convId,
          peer: ChatPeer(
            id: int.tryParse('${data['sender_id']}') ?? 0,
            name: '${data['sender_name'] ?? 'Chat'}',
          ),
        ),
      ),
    );
  }

  /// Thread activity push while the app is open: update the badge and show a notification.
  Future<void> _onThreadPushInForeground(Map<String, dynamic> data, RemoteNotification? n) async {
    PostsService().refreshUnread();
    await _localNotifications.show(
      id: 9500 + (int.tryParse('${data['post_id']}') ?? 0) % 400,
      title: n?.title ?? 'Ank Talks',
      body: n?.body ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          messagesChannelId,
          'Messages',
          channelDescription: 'New chat messages from consultants and clients',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.social,
        ),
      ),
      payload: jsonEncode({...data, 'type': 'thread_activity'}),
    );
  }

  void _openThreadNotifications() {
    if (ApiService().token == null) return;
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  /// Opens the right screen for a tapped push (chat, thread activity or call).
  void _routeFromData(Map<String, dynamic> data) {
    if (data['type'] == 'chat_message') {
      _openChatFromData(data);
    } else if (data['type'] == 'thread_activity') {
      _openThreadNotifications();
    } else {
      _handleCallFromData(data);
    }
  }

  /// Handle notification tap or action button
  void _onNotificationTapped(NotificationResponse response) async {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final peek = jsonDecode(payload) as Map<String, dynamic>;
      if (peek['type'] == 'chat_message') {
        _openChatFromData(peek);
        return;
      }
      if (peek['type'] == 'thread_activity') {
        _openThreadNotifications();
        return;
      }
    } catch (_) {}

    await cancelCallNotification();

    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      final actionId = response.actionId;

      if (actionId == 'decline') {
        // Mark room as rejected in Firestore & Backend
        final roomId = data['room_id'] ?? '';
        if (roomId.isNotEmpty) {
          try {
            await FirebaseFirestore.instance.collection('call_rooms').doc(roomId).update({
              'status': 'rejected',
            });
            await ApiService().respondCall(roomId: roomId, action: 'reject');
          } catch (_) {}
        }
      } else if (actionId == 'accept') {
        // User clicked "Accept Call" on notification! Connect directly to VideoCallScreen
        await _acceptAndOpenCall(data);
      } else {
        // Normal tap on notification body -> Open IncomingCallScreen once
        _handleCallFromData(data);
      }
    } catch (e) {
      debugPrint('Error handling notification tap: $e');
    }
  }

  Future<void> _acceptAndOpenCall(Map<String, dynamic> data) async {
    final roomId = (data['room_id'] ?? '') as String;
    if (roomId.isEmpty) return;

    // Immediately stop ringtones, cancel notifications, dismiss overlays and flag call active
    setCallActive(true);
    await CallSoundService().stopAllSounds();
    await cancelCallNotification();
    WhatsAppCallNotificationOverlay().dismiss();

    // Respond to backend
    try {
      await ApiService().respondCall(roomId: roomId, action: 'accept');
    } catch (_) {}

    // Update Firestore if available
    try {
      if (FirebaseSignalingService().isInitialized) {
        await FirebaseFirestore.instance.collection('call_rooms').doc(roomId).update({
          'status': 'accepted',
        });
      }
    } catch (_) {}

    final callerId = int.tryParse(data['caller_id']?.toString() ?? '0') ?? 0;
    final callerName = (data['caller_name'] ?? 'Client') as String;
    final callerAvatar = data['caller_avatar'] as String?;
    final callType = (data['call_type'] ?? 'video') as String;

    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => VideoCallScreen(
          roomId: roomId,
          receiverId: callerId,
          peerName: callerName,
          peerAvatar: callerAvatar,
          isCaller: false,
          callType: callType,
        ),
      ),
    );
  }

  void _handleCallFromData(Map<String, dynamic> data) {
    final roomId = data['room_id'] ?? '';
    if (roomId.isEmpty) return;

    if (_isInCall) return;
    WhatsAppCallNotificationOverlay().dismiss(stopSound: false);

    final myUser = ApiService().currentUser;
    final session = CallSessionModel(
      id: 0,
      roomId: roomId,
      callerId: int.tryParse(data['caller_id']?.toString() ?? '0') ?? 0,
      receiverId: myUser?.id ?? 0,
      callType: data['call_type'] ?? 'video',
      status: 'ringing',
      startTime: DateTime.now().toIso8601String(),
      peerName: data['caller_name'] ?? 'Ank Talks User',
      peerAvatar: data['caller_avatar'],
      peerTitle: data['caller_title'],
    );

    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => IncomingCallScreen(callSession: session),
      ),
    );
  }
}
