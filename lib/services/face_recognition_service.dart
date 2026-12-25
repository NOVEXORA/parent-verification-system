import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'face_match_decision.dart';

class FaceRecognitionException implements Exception {
  final String message;
  FaceRecognitionException(this.message);
  @override
  String toString() => message;
}

class FaceRecognitionService {
  FaceRecognitionService._();
  static final FaceRecognitionService instance = FaceRecognitionService._();

  static const int _inputSize = 112; // model expects 112x112 RGB
  static const int _outputSize = 192; // embedding vector length
  static const String _modelAsset = 'assets/models/mobilefacenet.tflite';

  static const double matchThreshold = faceMatchThreshold;

  Interpreter? _interpreter;

  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.15,
    ),
  );

  Future<void> _ensureModelLoaded() async {
    _interpreter ??= await Interpreter.fromAsset(_modelAsset);
  }

  Future<List<double>> getEmbedding(File imageFile) async {
    return (await getEmbeddingCandidates(imageFile)).first;
  }

  /// Returns embeddings for modest crop variations and their mirrored views.
  /// This reduces differences caused by webcam/mobile face boxes and preview
  /// mirroring while keeping all candidates from the same face detector.
  Future<List<List<double>>> getEmbeddingCandidates(File imageFile) async {
    await _ensureModelLoaded();

    final inputImage = InputImage.fromFile(imageFile);
    final faces = await _faceDetector.processImage(inputImage);

    if (faces.isEmpty) {
      throw FaceRecognitionException(
        'No face detected. Make sure the face is well-lit and facing the camera, then try again.',
      );
    }
    if (faces.length > 1) {
      throw FaceRecognitionException(
        'More than one face detected. Make sure only the parent is in the frame, then try again.',
      );
    }
    final face = faces.first;

    final bytes = await imageFile.readAsBytes();
    final decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) {
      throw FaceRecognitionException('Could not read the captured photo.');
    }
    final decoded = img.bakeOrientation(decodedImage);

    final box = face.boundingBox;
    final candidates = <List<double>>[];
    for (final padding in [1.08, 1.25, 1.4]) {
      final cropSize = (max(box.width, box.height) * padding)
          .round()
          .clamp(1, min(decoded.width, decoded.height))
          .toInt();
      final left = ((box.left + box.width / 2) - cropSize / 2)
          .round().clamp(0, decoded.width - cropSize).toInt();
      final top = ((box.top + box.height / 2) - cropSize / 2)
          .round().clamp(0, decoded.height - cropSize).toInt();
      final cropped = img.copyCrop(decoded, x: left, y: top,
          width: cropSize, height: cropSize);
      final resized = img.copyResize(cropped, width: _inputSize, height: _inputSize);
      for (final view in [resized, img.flipHorizontal(resized)]) {
        final output = [List<double>.filled(_outputSize, 0.0)];
        _interpreter!.run(_toInputTensor(view), output);
        candidates.add(List<double>.from(output[0]));
      }
    }
    return candidates;
  }

  Future<List<double>> getEmbeddingFromBytes(Uint8List bytes) async {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'parent-face-${DateTime.now().microsecondsSinceEpoch}.jpg',
    );

    try {
      await file.writeAsBytes(bytes, flush: true);
      return await getEmbedding(file);
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<List<List<double>>> getEmbeddingCandidatesFromBytes(Uint8List bytes) async {
    final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}'
        'parent-face-${DateTime.now().microsecondsSinceEpoch}.jpg');
    try {
      await file.writeAsBytes(bytes, flush: true);
      return await getEmbeddingCandidates(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  /// [1, size, size, 3] Float32 tensor, pixels normalized to roughly [-1, 1].
  List<List<List<List<double>>>> _toInputTensor(img.Image image) {
    return [
      List.generate(_inputSize, (y) {
        return List.generate(_inputSize, (x) {
          final pixel = image.getPixel(x, y);
          return [
            (pixel.r - 127.5) / 128.0,
            (pixel.g - 127.5) / 128.0,
            (pixel.b - 127.5) / 128.0,
          ];
        });
      }),
    ];
  }

  /// Cosine similarity between two embeddings — 1.0 = identical direction,
  /// -1.0 = opposite. Returns -1 if either vector is empty/invalid.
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

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _faceDetector.close();
  }
}
