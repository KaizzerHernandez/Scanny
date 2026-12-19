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

class ScannerService {
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  Future<ScannerResult> recognizeStudentIdFromFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizedText = await _textRecognizer.processImage(inputImage);
    final extracted = Validators.extractStudentIdFromText(recognizedText.text);
    return ScannerResult(
      rawText: recognizedText.text,
      extractedStudentId: extracted,
    );
  }

  Future<void> dispose() async {
    await _textRecognizer.close();
  }
}
