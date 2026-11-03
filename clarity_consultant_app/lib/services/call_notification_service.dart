import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'call_sound_service.dart';
import '../models/call_session_model.dart';
import '../screens/incoming_call_screen.dart';
import 'api_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  final data = message.data;
  final roomId = data['room_id'] ?? message.notification?.title;
  if (roomId != null && roomId.toString().isNotEmpty) {
    await CallNotificationService().showIncomingCallNotification(
      roomId: data['room_id'] ?? '',
      callerName: data['caller_name'] ?? message.notification?.title ?? 'Clarity Call',
      callerAvatar: data['caller_avatar'],
      callerTitle: data['caller_title'],
      callType: data['call_type'] ?? 'video',
    );
  }
}

class CallNotificationService {
  static final CallNotificationService _instance = CallNotificationService._internal();
  factory CallNotificationService() => _instance;
  CallNotificationService._internal();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const int notificationId = 8888;
  static const String channelId = 'clarity_incoming_calls';
  static const String channelName = 'Incoming Video Calls';

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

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
        if (data['type'] == 'incoming_call' || data['room_id'] != null) {
          showIncomingCallNotification(
            roomId: data['room_id'] ?? '',
            callerName: data['caller_name'] ?? 'Clarity Call',
            callerAvatar: data['caller_avatar'],
            callerTitle: data['caller_title'],
            callType: data['call_type'] ?? 'video',
          );
        }
      });

      // Message Opened App Handler (when user taps push notification while app is in background/closed)
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _handleCallFromData(message.data);
      });

      // Check initial message if app launched from terminated state
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleCallFromData(initialMessage.data);
      }
    } catch (e) {
      debugPrint('ℹ Firebase Messaging init error (non-fatal): $e');
    }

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
      body: '$callerName is calling you on Clarity...',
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

  /// Handle notification tap or action button
  void _onNotificationTapped(NotificationResponse response) async {
    await cancelCallNotification();

    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      final actionId = response.actionId;

      if (actionId == 'decline') {
        // Mark room as rejected in Firestore
        final roomId = data['room_id'] ?? '';
        if (roomId.isNotEmpty) {
          try {
            await FirebaseFirestore.instance.collection('call_rooms').doc(roomId).update({
              'status': 'rejected',
            });
          } catch (_) {}
        }
      } else {
        // 'accept' or normal tap -> Open IncomingCallScreen
        _handleCallFromData(data);
      }
    } catch (e) {
      debugPrint('Error handling notification tap: $e');
    }
  }

  void _handleCallFromData(Map<String, dynamic> data) {
    final roomId = data['room_id'] ?? '';
    if (roomId.isEmpty) return;

    final myUser = ApiService().currentUser;
    final session = CallSessionModel(
      id: 0,
      roomId: roomId,
      callerId: int.tryParse(data['caller_id']?.toString() ?? '0') ?? 0,
      receiverId: myUser?.id ?? 0,
      callType: data['call_type'] ?? 'video',
      status: 'ringing',
      startTime: DateTime.now().toIso8601String(),
      peerName: data['caller_name'] ?? 'Clarity User',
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
