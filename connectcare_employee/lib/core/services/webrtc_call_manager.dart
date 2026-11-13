import 'dart:async';
import 'dart:convert';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../constants/api_endpoints.dart';
import 'api_service.dart';

class WebRtcCallManager {
  RTCPeerConnection? _peerConnection;
  MediaStream? localStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();
  Timer? _signalPollTimer;
  final Set<String> _processedSignalIds = <String>{};

  Future<void> initRenderers() async {
    await localRenderer.initialize();
    await remoteRenderer.initialize();
  }

  Future<void> startCall({
    required String roomId,
    required bool isVideo,
    required bool isCaller,
    required void Function() onRemoteStream,
  }) async {
    final Map<String, dynamic> mediaConstraints = <String, dynamic>{
      'audio': true,
      'video': isVideo
          ? <String, dynamic>{
        'facingMode': 'user',
        'width': <String, dynamic>{'ideal': 640},
        'height': <String, dynamic>{'ideal': 480},
      }
          : false,
    };

    localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    localRenderer.srcObject = localStream;

    final Map<String, dynamic> config = <String, dynamic>{
      'iceServers': <dynamic>[
        <String, dynamic>{'urls': 'stun:stun.l.google.com:19302'},
        <String, dynamic>{'urls': 'stun:stun1.l.google.com:19302'},
      ],
    };

    _peerConnection = await createPeerConnection(config);

    localStream?.getTracks().forEach((MediaStreamTrack track) {
      _peerConnection?.addTrack(track, localStream!);
    });

    _peerConnection?.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams[0];
        onRemoteStream();
      }
    };

    _peerConnection?.onIceCandidate = (RTCIceCandidate candidate) async {
      if (candidate.candidate != null) {
        await _sendSignal(roomId, 'ice', <String, dynamic>{
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };

    if (isCaller) {
      final RTCSessionDescription offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);
      await _sendSignal(roomId, 'offer', <String, dynamic>{
        'sdp': offer.sdp,
        'type': offer.type,
      });
    }

    _signalPollTimer = Timer.periodic(
      const Duration(seconds: 2),
          (_) => _pollSignals(roomId),
    );
  }

  Future<void> _sendSignal(
      String roomId,
      String type,
      Map<String, dynamic> payload,
      ) async {
    try {
      await ApiService.post(ApiEndpoints.callSignal, <String, dynamic>{
        'room_id': roomId,
        'type': type,
        'signal_type': type,
        'data': jsonEncode(payload),
        'signal_data': jsonEncode(payload),
      });
    } catch (_) {}
  }

  Future<void> _pollSignals(String roomId) async {
    try {
      final dynamic res =
      await ApiService.get('${ApiEndpoints.callSignal}?room_id=$roomId');
      final List<dynamic> signals = (res is List)
          ? res
          : List<dynamic>.from(res['signals'] ?? res['data'] ?? <dynamic>[]);

      for (final dynamic s in signals) {
        final String sigId =
        (s['id'] ?? '${s['type']}_${s.hashCode}').toString();
        if (_processedSignalIds.contains(sigId)) continue;
        _processedSignalIds.add(sigId);

        final String type = (s['type'] ?? s['signal_type'] ?? '').toString();
        final dynamic rawData = s['data'] ?? s['signal_data'];
        final Map<String, dynamic> data = rawData is String
            ? Map<String, dynamic>.from(jsonDecode(rawData))
            : Map<String, dynamic>.from(rawData ?? <String, dynamic>{});

        if (type == 'offer' && _peerConnection != null) {
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(
              data['sdp']?.toString(),
              (data['type'] ?? 'offer').toString(),
            ),
          );
          final RTCSessionDescription answer =
          await _peerConnection!.createAnswer();
          await _peerConnection!.setLocalDescription(answer);
          await _sendSignal(roomId, 'answer', <String, dynamic>{
            'sdp': answer.sdp,
            'type': answer.type,
          });
        } else if (type == 'answer' && _peerConnection != null) {
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(
              data['sdp']?.toString(),
              (data['type'] ?? 'answer').toString(),
            ),
          );
        } else if (type == 'ice' &&
            _peerConnection != null &&
            data['candidate'] != null) {
          final int? mLineIndex = data['sdpMLineIndex'] is int
              ? data['sdpMLineIndex'] as int
              : int.tryParse(data['sdpMLineIndex']?.toString() ?? '');
          await _peerConnection!.addCandidate(
            RTCIceCandidate(
              data['candidate']?.toString(),
              data['sdpMid']?.toString(),
              mLineIndex,
            ),
          );
        }
      }
    } catch (_) {}
  }

  void toggleMute(bool mute) {
    localStream?.getAudioTracks().forEach((MediaStreamTrack track) {
      track.enabled = !mute;
    });
  }

  void toggleCamera(bool cameraOff) {
    localStream?.getVideoTracks().forEach((MediaStreamTrack track) {
      track.enabled = !cameraOff;
    });
  }

  Future<void> switchCamera() async {
    final List<MediaStreamTrack> videoTracks =
        localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (videoTracks.isNotEmpty) {
      await Helper.switchCamera(videoTracks.first);
    }
  }

  Future<void> dispose() async {
    _signalPollTimer?.cancel();
    localStream?.getTracks().forEach((MediaStreamTrack t) => t.stop());
    await localStream?.dispose();
    await _peerConnection?.close();
    await localRenderer.dispose();
    await remoteRenderer.dispose();
  }
}