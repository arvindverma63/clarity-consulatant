import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../constants.dart';

typedef OnIceCandidateCallback = void Function(RTCIceCandidate candidate);

class WebRtcService {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  RTCVideoRenderer localRenderer = RTCVideoRenderer();
  RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  bool isMuted = false;
  bool isCameraOff = false;
  bool isSpeakerOn = true;

  OnIceCandidateCallback? onIceCandidate;
  Function()? onRemoteStreamAdded;

  // Queue candidates that arrive before setRemoteDescription is called
  final List<Map<String, dynamic>> _pendingCandidates = [];
  bool _remoteDescSet = false;

  Future<void> initRenderers() async {
    await localRenderer.initialize();
    await remoteRenderer.initialize();
  }

  Future<void> openUserMedia({bool isVideo = true}) async {
    final Map<String, dynamic> mediaConstraints = {
      'audio': true,
      'video': isVideo
          ? {
              'mandatory': {
                'minWidth': '640',
                'minHeight': '480',
                'minFrameRate': '30',
              },
              'facingMode': 'user',
              'optional': [],
            }
          : false,
    };

    try {
      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      localRenderer.srcObject = _localStream;
    } catch (e) {
      debugPrint('Error getting user media: $e');
    }
  }

  Future<void> createPeerConnectionInstance() async {
    _peerConnection = await createPeerConnection(AppConstants.rtcConfiguration);

    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      if (onIceCandidate != null) {
        onIceCandidate!(candidate);
      }
    };

    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        remoteRenderer.srcObject = _remoteStream;
        if (onRemoteStreamAdded != null) {
          onRemoteStreamAdded!();
        }
      }
    };

    // Add local tracks to peer connection
    if (_localStream != null) {
      for (var track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }
    }
  }

  Future<RTCSessionDescription> createOffer() async {
    final Map<String, dynamic> offerConstraints = {
      'mandatory': {
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': true,
      },
      'optional': [],
    };

    RTCSessionDescription description = await _peerConnection!.createOffer(offerConstraints);
    await _peerConnection!.setLocalDescription(description);
    return description;
  }

  Future<RTCSessionDescription> createAnswer() async {
    final Map<String, dynamic> answerConstraints = {
      'mandatory': {
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': true,
      },
      'optional': [],
    };

    RTCSessionDescription description = await _peerConnection!.createAnswer(answerConstraints);
    await _peerConnection!.setLocalDescription(description);
    return description;
  }

  Future<void> setRemoteDescription(String sdp, String type) async {
    final description = RTCSessionDescription(sdp, type);
    await _peerConnection?.setRemoteDescription(description);
    _remoteDescSet = true;
    // Apply any candidates that arrived before remote description was ready
    for (final c in List<Map<String, dynamic>>.from(_pendingCandidates)) {
      try {
        await _peerConnection?.addCandidate(
          RTCIceCandidate(c['candidate'], c['sdpMid'], c['sdpMLineIndex']),
        );
      } catch (e) {
        debugPrint('Queued ICE candidate error: $e');
      }
    }
    _pendingCandidates.clear();
  }

  Future<void> addIceCandidate(Map<String, dynamic> candidateData) async {
    if (!_remoteDescSet) {
      // Queue until setRemoteDescription is called
      _pendingCandidates.add(Map<String, dynamic>.from(candidateData));
      return;
    }
    final candidate = RTCIceCandidate(
      candidateData['candidate'],
      candidateData['sdpMid'],
      candidateData['sdpMLineIndex'],
    );
    await _peerConnection?.addCandidate(candidate);
  }

  void toggleAudio() {
    if (_localStream != null) {
      final audioTracks = _localStream!.getAudioTracks();
      if (audioTracks.isNotEmpty) {
        isMuted = !isMuted;
        audioTracks[0].enabled = !isMuted;
      }
    }
  }

  void toggleVideo() {
    if (_localStream != null) {
      final videoTracks = _localStream!.getVideoTracks();
      if (videoTracks.isNotEmpty) {
        isCameraOff = !isCameraOff;
        videoTracks[0].enabled = !isCameraOff;
      }
    }
  }

  Future<void> switchCamera() async {
    if (_localStream != null) {
      final videoTracks = _localStream!.getVideoTracks();
      if (videoTracks.isNotEmpty) {
        await Helper.switchCamera(videoTracks[0]);
      }
    }
  }

  void toggleSpeaker() {
    isSpeakerOn = !isSpeakerOn;
    Helper.setSpeakerphoneOn(isSpeakerOn);
  }

  /// Captures a live frame from the remote video track (if available)
  Future<Uint8List?> captureRemoteFrame() async {
    try {
      if (_remoteStream != null) {
        final videoTracks = _remoteStream!.getVideoTracks();
        if (videoTracks.isNotEmpty) {
          final byteBuffer = await videoTracks[0].captureFrame();
          return byteBuffer.asUint8List();
        }
      }
    } catch (e) {
      debugPrint('Error in captureRemoteFrame: $e');
    }
    return null;
  }

  Future<void> dispose() async {
    _pendingCandidates.clear();
    _remoteDescSet = false;
    try {
      _localStream?.getTracks().forEach((track) => track.stop());
      await _localStream?.dispose();
      await _peerConnection?.close();
      await _peerConnection?.dispose();
      await localRenderer.dispose();
      await remoteRenderer.dispose();
    } catch (e) {
      debugPrint('Error disposing WebRTC: $e');
    }
  }
}
