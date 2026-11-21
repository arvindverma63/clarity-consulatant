import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

/// Monitors the local camera for face presence.
/// When no face is detected for [gracePeriodChecks] × [checkInterval] seconds,
/// [onFaceChanged] is called with false. Called with true when a face returns.
class FaceGuardService {
  final Duration checkInterval;
  final int gracePeriodChecks; // consecutive no-face checks before triggering

  FaceGuardService({
    this.checkInterval = const Duration(seconds: 2),
    this.gracePeriodChecks = 2, // 4 s grace by default
  });

  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableClassification: false,
      enableLandmarks: false,
      enableContours: false,
      enableTracking: false,
      minFaceSize: 0.1,
    ),
  );

  Timer? _timer;
  bool _facePresent = true;
  int _noFaceCount = 0;
  bool _disposed = false;
  bool _busy = false; // prevent overlapping checks

  /// Called whenever face presence changes. true = face detected, false = gone.
  void Function(bool hasFace)? onFaceChanged;

  /// Start periodic face checks using frames from [localRenderer].
  void start(RTCVideoRenderer localRenderer) {
    _timer?.cancel();
    _noFaceCount = 0;
    _facePresent = true;
    _timer = Timer.periodic(checkInterval, (_) => _check(localRenderer));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _check(RTCVideoRenderer renderer) async {
    if (_disposed || _busy) return;
    _busy = true;
    try {
      final w = renderer.videoWidth;
      final h = renderer.videoHeight;
      if (w == 0 || h == 0) return;

      final src = renderer.srcObject;
      if (src == null) return;
      final tracks = src.getVideoTracks();
      if (tracks.isEmpty) return;

      // Capture raw pixels from the local video track
      final ByteBuffer buffer = await tracks[0].captureFrame();
      final Uint8List rawBytes = buffer.asUint8List();
      if (rawBytes.isEmpty) return;

      // Convert raw ARGB (Android) / BGRA (iOS) → JPEG so ML Kit can read it
      late img.Image rawImage;
      if (Platform.isIOS) {
        rawImage = img.Image.fromBytes(
          width: w,
          height: h,
          bytes: buffer,
          order: img.ChannelOrder.bgra,
        );
      } else {
        rawImage = img.Image.fromBytes(
          width: w,
          height: h,
          bytes: buffer,
          order: img.ChannelOrder.argb,
        );
      }

      final Uint8List jpegBytes = img.encodeJpg(rawImage, quality: 80);

      // Write to a temp file — ML Kit reads from file reliably cross-platform
      final String tmpPath = '${Directory.systemTemp.path}/fg_frame.jpg';
      await File(tmpPath).writeAsBytes(jpegBytes, flush: true);

      final InputImage inputImage = InputImage.fromFilePath(tmpPath);
      final List<Face> faces = await _detector.processImage(inputImage);

      if (_disposed) return;

      final bool hasFace = faces.isNotEmpty;
      if (hasFace) {
        _noFaceCount = 0;
        if (!_facePresent) {
          _facePresent = true;
          onFaceChanged?.call(true);
        }
      } else {
        _noFaceCount++;
        if (_noFaceCount >= gracePeriodChecks && _facePresent) {
          _facePresent = false;
          onFaceChanged?.call(false);
        }
      }
    } catch (e) {
      debugPrint('FaceGuard: $e');
    } finally {
      _busy = false;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _timer?.cancel();
    await _detector.close();
  }
}
