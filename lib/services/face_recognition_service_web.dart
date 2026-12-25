import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart' as litert;
import 'package:image/image.dart' as img;

import 'face_match_decision.dart';

@JS('parentFaceBridgeReady')
external JSPromise<JSAny?> get _parentFaceBridgeReady;

@JS('initializeParentFaceDetector')
external JSPromise<JSAny?> _initializeParentFaceDetector();

@JS('detectParentFace')
external JSPromise<JSString?> _detectParentFace(JSString imageDataUrl);

class FaceRecognitionException implements Exception
 {
  FaceRecognitionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FaceRecognitionService {
  FaceRecognitionService._();

  static final FaceRecognitionService instance = FaceRecognitionService._();
  static const double matchThreshold = faceMatchThreshold;
  static const int _inputSize = 112;
  static const int _outputSize = 192;
  static const String _modelAsset = 'assets/models/mobilefacenet.tflite';

  litert.Interpreter? _interpreter;

  Future<void> _ensureInitialized() async {
    await litert.initializeWeb();
    await _parentFaceBridgeReady.toDart;
    await _initializeParentFaceDetector().toDart;
    _interpreter ??= await litert.Interpreter.fromAsset(_modelAsset);
  }

  Future<List<double>> getEmbeddingFromBytes(Uint8List bytes) async {
    return (await getEmbeddingCandidatesFromBytes(bytes)).first;
  }

  /// Crop and mirror variants tolerate detector and camera orientation drift.
  Future<List<List<double>>> getEmbeddingCandidatesFromBytes(Uint8List bytes) async {
    await _ensureInitialized();

    final decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) {
      throw FaceRecognitionException('Could not read the captured photo.');
    }
    final decoded = img.bakeOrientation(decodedImage);

    final faceJson = await _detectParentFace(
      'data:image/jpeg;base64,${base64Encode(bytes)}'.toJS,
    ).toDart;
    if (faceJson == null) {
      throw FaceRecognitionException(
        'No face detected. Make sure the face is well-lit and facing the camera, then try again.',
      );
    }

    final face = jsonDecode(faceJson.toDart) as Map<String, dynamic>;
    if (face['multipleFaces'] == true) {
      throw FaceRecognitionException(
        'More than one face detected. Make sure only the parent is in the frame, then try again.',
      );
    }
    final faceLeft = (face['left'] as num).toDouble() * decoded.width;
    final faceTop = (face['top'] as num).toDouble() * decoded.height;
    final faceWidth = (face['width'] as num).toDouble() * decoded.width;
    final faceHeight = (face['height'] as num).toDouble() * decoded.height;
    final candidates = <List<double>>[];
    for (final padding in [1.08, 1.25, 1.4]) {
      final cropSize = (max(faceWidth, faceHeight) * padding)
          .round().clamp(1, min(decoded.width, decoded.height)).toInt();
      final left = ((faceLeft + faceWidth / 2) - cropSize / 2)
          .round().clamp(0, decoded.width - cropSize).toInt();
      final top = ((faceTop + faceHeight / 2) - cropSize / 2)
          .round().clamp(0, decoded.height - cropSize).toInt();
      final cropped = img.copyCrop(decoded, x: left, y: top,
          width: cropSize, height: cropSize);
      final resized = img.copyResize(cropped, width: _inputSize, height: _inputSize);
      for (final view in [resized, img.flipHorizontal(resized)]) {
        final input = [
          List.generate(_inputSize, (y) => List.generate(_inputSize, (x) {
            final pixel = view.getPixel(x, y);
            return [(pixel.r - 127.5) / 128.0,
              (pixel.g - 127.5) / 128.0,
              (pixel.b - 127.5) / 128.0];
          }))
        ];
        final output = [List<double>.filled(_outputSize, 0)];
        _interpreter!.run(input, output);
        candidates.add(List<double>.from(output.first));
      }
    }
    return candidates;
  }

  double compare(List<double> a, List<double> b) {
    if (a.isEmpty || b.isEmpty || a.length != b.length) return -1;
    double dot = 0, normA = 0, normB = 0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA == 0 || normB == 0) return -1;
    return dot / (sqrt(normA) * sqrt(normB));
  }
}
