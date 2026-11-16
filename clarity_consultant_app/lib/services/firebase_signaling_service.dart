import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import '../firebase_options.dart';
import 'api_service.dart';

class FirebaseSignalingService {
  static final FirebaseSignalingService _instance = FirebaseSignalingService._internal();
  factory FirebaseSignalingService() => _instance;
  FirebaseSignalingService._internal();

  bool isInitialized = false;
  FirebaseFirestore? _firestore;

  Future<bool> init() async {
    if (isInitialized) return true;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _firestore = FirebaseFirestore.instance;
      isInitialized = true;
      debugPrint('✓ Firebase Signaling Engine initialized successfully with project: clarity-7ee08');
      return true;
    } catch (e) {
      debugPrint('ℹ Firebase not configured yet, continuing with PHP WebRTC signaling: $e');
      isInitialized = false;
      return false;
    }
  }

  // 1. Create a Call Room with WebRTC Offer
  Future<bool> createRoom({
    required String roomId,
    required int callerId,
    required int receiverId,
    required String callType,
    required RTCSessionDescription offer,
    String? callerName,
    String? callerAvatar,
    String? callerTitle,
  }) async {
    if (!isInitialized || _firestore == null) return false;

    try {
      final roomRef = _firestore!.collection('call_rooms').doc(roomId);
      await roomRef.set({
        'room_id': roomId,
        'caller_id': callerId,
        'receiver_id': receiverId,
        'call_type': callType,
        'status': 'ringing',
        'caller_name': callerName,
        'caller_avatar': callerAvatar,
        'caller_title': callerTitle,
        'offer': {
          'type': offer.type,
          'sdp': offer.sdp,
        },
        'created_at': FieldValue.serverTimestamp(),
      });

      // Dispatch FCM Push Notification to wake up receiver's device if closed
      _dispatchFcmPush(
        receiverId: receiverId,
        roomId: roomId,
        callerId: callerId,
        callerName: callerName ?? 'Ank Talks Call',
        callerAvatar: callerAvatar,
        callerTitle: callerTitle,
        callType: callType,
      );

      return true;
    } catch (e) {
      debugPrint('Error creating Firebase call room: $e');
      return false;
    }
  }

  // 2. Accept Call Room with WebRTC Answer
  Future<bool> answerRoom({
    required String roomId,
    required RTCSessionDescription answer,
  }) async {
    if (!isInitialized || _firestore == null) return false;

    try {
      final roomRef = _firestore!.collection('call_rooms').doc(roomId);
      await roomRef.update({
        'status': 'accepted',
        'answer': {
          'type': answer.type,
          'sdp': answer.sdp,
        },
      });
      return true;
    } catch (e) {
      debugPrint('Error answering Firebase call room: $e');
      return false;
    }
  }

  // 3. Real-time Listener for Answer (Caller listens to Answer & Status)
  StreamSubscription? listenForAnswer({
    required String roomId,
    required Function(RTCSessionDescription) onAnswer,
    Function()? onRejected,
  }) {
    if (!isInitialized || _firestore == null) return null;

    final roomRef = _firestore!.collection('call_rooms').doc(roomId);
    return roomRef.snapshots().listen(
      (snapshot) {
        if (!snapshot.exists) return;
        final data = snapshot.data();
        if (data != null) {
          if (data['status'] == 'rejected') {
            onRejected?.call();
          } else if (data['status'] == 'accepted' && data['answer'] != null) {
            final answerMap = data['answer'];
            final answer = RTCSessionDescription(
              answerMap['sdp'],
              answerMap['type'],
            );
            onAnswer(answer);
          }
        }
      },
      onError: (error) {
        debugPrint('listenForAnswer stream notice: $error');
      },
    );
  }

  // Reject Call Room
  Future<void> rejectRoom(String roomId) async {
    if (!isInitialized || _firestore == null) return;
    try {
      final roomRef = _firestore!.collection('call_rooms').doc(roomId);
      await roomRef.update({'status': 'rejected'});
    } catch (e) {
      debugPrint('Error rejecting Firebase call room: $e');
    }
  }

  // 4. Send ICE Candidate
  Future<void> sendViolationAlert({
    required String roomId,
    required int reportedUserId,
    required String reason,
  }) async {
    if (!isInitialized || _firestore == null) return;
    try {
      await _firestore!.collection('call_rooms').doc(roomId).update({
        'violation_alert': {
          'reported_user_id': reportedUserId,
          'reason': reason,
          'timestamp': FieldValue.serverTimestamp(),
        }
      });
    } catch (e) {
      debugPrint('Error sending violation alert to Firebase: $e');
    }
  }

  Future<void> sendTalktimeWarning({
    required String roomId,
    required int remainingSeconds,
  }) async {
    if (!isInitialized || _firestore == null) return;
    try {
      await _firestore!.collection('call_rooms').doc(roomId).update({
        'talktime_warning': {
          'remaining_seconds': remainingSeconds,
          'timestamp': FieldValue.serverTimestamp(),
        }
      });
    } catch (e) {
      debugPrint('Error sending talktime warning to Firebase: $e');
    }
  }

  StreamSubscription? listenForRoomEvents({
    required String roomId,
    required Function(Map<String, dynamic> data) onEvent,
  }) {
    if (!isInitialized || _firestore == null) return null;
    final roomRef = _firestore!.collection('call_rooms').doc(roomId);
    return roomRef.snapshots().listen(
      (snapshot) {
        if (!snapshot.exists) return;
        final data = snapshot.data();
        if (data != null) {
          onEvent(data);
        }
      },
      onError: (e) => debugPrint('listenForRoomEvents error: $e'),
    );
  }

  Future<void> sendIceCandidate({
    required String roomId,
    required RTCIceCandidate candidate,
    required bool isCaller,
  }) async {
    if (!isInitialized || _firestore == null) return;

    try {
      final subCollection = isCaller ? 'caller_candidates' : 'receiver_candidates';
      final candidatesRef = _firestore!
          .collection('call_rooms')
          .doc(roomId)
          .collection(subCollection);

      await candidatesRef.add({
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error sending ICE candidate to Firebase: $e');
    }
  }

  // 5. Real-time Listener for Remote ICE Candidates
  StreamSubscription? listenForRemoteCandidates({
    required String roomId,
    required bool isCaller,
    required Function(RTCIceCandidate) onCandidate,
  }) {
    if (!isInitialized || _firestore == null) return null;

    // Caller listens to receiver_candidates; Receiver listens to caller_candidates
    final subCollection = isCaller ? 'receiver_candidates' : 'caller_candidates';
    final candidatesRef = _firestore!
        .collection('call_rooms')
        .doc(roomId)
        .collection(subCollection);

    return candidatesRef.snapshots().listen(
      (snapshot) {
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final data = change.doc.data();
            if (data != null) {
              final candidate = RTCIceCandidate(
                data['candidate'],
                data['sdpMid'],
                data['sdpMLineIndex'],
              );
              onCandidate(candidate);
            }
          }
        }
      },
      onError: (error) {
        debugPrint('listenForRemoteCandidates stream notice: $error');
      },
    );
  }

  // 6. Real-time Incoming Call Listener (Zero Polling)
  StreamSubscription? listenForIncomingCalls({
    required int myUserId,
    required Function(Map<String, dynamic> callData) onIncomingCall,
  }) {
    if (!isInitialized || _firestore == null || myUserId <= 0) return null;

    final query = _firestore!
        .collection('call_rooms')
        .where('receiver_id', isEqualTo: myUserId)
        .where('status', isEqualTo: 'ringing')
        .limit(1);

    return query.snapshots().listen(
      (snapshot) {
        if (snapshot.docs.isNotEmpty) {
          final doc = snapshot.docs.first;
          final data = doc.data();
          onIncomingCall(data);
        }
      },
      onError: (error) {
        debugPrint('Firestore incoming call stream notice (using REST polling): $error');
      },
    );
  }

  // 7. End / Hangup Room
  Future<void> endRoom(String roomId) async {
    if (!isInitialized || _firestore == null) return;

    try {
      final roomRef = _firestore!.collection('call_rooms').doc(roomId);
      await roomRef.update({'status': 'ended'});
    } catch (e) {
      debugPrint('Error ending Firebase call room: $e');
    }
  }

  Future<void> _dispatchFcmPush({
    required int receiverId,
    required String roomId,
    required int callerId,
    required String callerName,
    String? callerAvatar,
    String? callerTitle,
    required String callType,
  }) async {
    try {
      // 1. Dispatch via Hostinger Backend API
      ApiService().notifyIncomingCall(
        receiverId: receiverId,
        roomId: roomId,
        callType: callType,
      );

      // 2. Direct FCM push to receiver's registered token from Firestore
      if (_firestore != null) {
        final recDoc = await _firestore!.collection('users').doc('$receiverId').get();
        if (recDoc.exists && recDoc.data()?['fcm_token'] != null) {
          final fcmToken = recDoc.data()!['fcm_token'] as String;
          if (fcmToken.isNotEmpty) {
            final fcmPayload = {
              'to': fcmToken,
              'priority': 'high',
              'content_available': true,
              'notification': {
                'title': '📞 Incoming ${callType.toUpperCase()} Call',
                'body': '$callerName is calling you on Ank Talks...',
                'sound': 'whatsapp_ringtone',
                'android_channel_id': 'clarity_incoming_calls',
                'click_action': 'FLUTTER_NOTIFICATION_CLICK',
              },
              'data': {
                'type': 'incoming_call',
                'room_id': roomId,
                'caller_id': '$callerId',
                'caller_name': callerName,
                'caller_avatar': callerAvatar ?? '',
                'caller_title': callerTitle ?? '',
                'call_type': callType,
                'click_action': 'FLUTTER_NOTIFICATION_CLICK',
              },
            };

            await http.post(
              Uri.parse('https://fcm.googleapis.com/fcm/send'),
              headers: {
                'Authorization': 'key=AIzaSyC7SJXT92-2JCE_l7rESoXXFufV_zBnqnA',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(fcmPayload),
            ).timeout(const Duration(seconds: 4));
          }
        }
      }
    } catch (e) {
      debugPrint('FCM dispatch note: $e');
    }
  }

  // --- Realtime In-Call Chat / Security Notes ---

  Future<void> sendCallChatMessage({
    required String roomId,
    required int senderId,
    required String senderName,
    required String senderRole,
    required String message,
  }) async {
    if (!isInitialized || _firestore == null) return;
    try {
      await _firestore!
          .collection('call_rooms')
          .doc(roomId)
          .collection('messages')
          .add({
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_role': senderRole,
        'message': message,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error sending firestore call chat message: $e');
    }
  }

  Stream<QuerySnapshot>? listenCallChatMessages(String roomId) {
    if (!isInitialized || _firestore == null) return null;
    try {
      return _firestore!
          .collection('call_rooms')
          .doc(roomId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .snapshots();
    } catch (e) {
      debugPrint('Error listening to call messages: $e');
      return null;
    }
  }
}
