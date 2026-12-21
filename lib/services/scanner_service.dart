import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../utils/validators.dart';

class ScannerResult {
  final String rawText;
  final String? extractedStudentId;

  const ScannerResult({
    required this.rawText,
    this.extractedStudentId,
  });
}

/// On-device OCR service powered by Google ML Kit Text Recognition.
class ScannerService {
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Extracts a Student ID from a captured image file path.
  Future<ScannerResult> recognizeStudentIdFromFile(String imagePath) async {
    // Load the image file into ML Kit and run OCR.
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizedText = await _textRecognizer.processImage(inputImage);
    // Search recognized text for a valid Student ID pattern.
    final extracted = Validators.extractStudentIdFromText(recognizedText.text);
    return ScannerResult(
      rawText: recognizedText.text,
      extractedStudentId: extracted,
    );
  }

  /// Extracts a Student ID from a live camera stream frame.
  Future<ScannerResult?> recognizeStudentIdFromCameraImage(
    CameraImage image,
    CameraDescription camera,
  ) async {
    // Convert raw camera frame bytes into ML Kit InputImage.
    final inputImage = _toInputImage(image, camera);
    if (inputImage == null) return null;

    // Run on-device text recognition and extract Student ID if present.
    final recognizedText = await _textRecognizer.processImage(inputImage);
    final extracted = Validators.extractStudentIdFromText(recognizedText.text);
    return ScannerResult(
      rawText: recognizedText.text,
      extractedStudentId: extracted,
    );
  }

  /// Converts CameraImage planes and sensor rotation into ML Kit's InputImage format.
  InputImage? _toInputImage(CameraImage image, CameraDescription camera) {
    // Resolve camera sensor orientation into ML Kit rotation enum.
    final rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    if (rotation == null) return null;

    // Ensure pixel format is supported on the current platform.
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    final isAndroidSupported = format == InputImageFormat.nv21 ||
        format == InputImageFormat.yuv_420_888;
    if (format == null ||
        (Platform.isAndroid && !isAndroidSupported) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }

    if (image.planes.isEmpty) return null;

    // Concatenate all image plane bytes into a single contiguous buffer.
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    // Build InputImage with frame dimensions, rotation, and stride metadata.
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  /// Releases native ML Kit recognizer resources.
  Future<void> dispose() async {
    await _textRecognizer.close();
  }
}
