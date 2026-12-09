import 'dart:io';
import 'receipt_parser.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OCRService {
  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Extract data from a receipt image
  Future<Map<String, dynamic>> extractReceiptData(File imageFile) async {
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final recognizedText = await _textRecognizer.processImage(inputImage);

      final extractedData = parseReceiptText(recognizedText.text);
      return extractedData;
    } catch (e) {
      throw Exception('Failed to extract receipt data: $e');
    }
  }

  /// Parse receipt text and extract relevant information
  Map<String, dynamic> parseReceiptText(String text) {
    final Map<String, dynamic> data = {
      'rawText': text,
      'amount': extractAmount(text),
      'date': extractDate(text),
      'merchant': extractMerchant(text),
    };

    return data;
  }

  /// Prefer labelled totals over payment and component amounts.
  double? extractAmount(String text) => ReceiptParser.amount(text);

  /// Parse receipt dates without normalizing invalid calendar days.
  DateTime? extractDate(String text) => ReceiptParser.date(text);

  /// Extract merchant name from receipt text
  String? extractMerchant(String text) {
    // Try to find merchant name (usually in the first few lines)
    final lines = text.split('\n');

    // Take first non-empty line that's not a number or date
    for (var i = 0; i < lines.length && i < 5; i++) {
      final line = lines[i].trim();

      // Skip empty lines, lines with only numbers, or very short lines
      if (line.isEmpty || line.length < 3) continue;
      if (RegExp(r'^[\d\s\-/:.]+$').hasMatch(line)) continue;

      // Check if it looks like a company name (contains letters and reasonable length)
      if (RegExp(r'[a-zA-Z]{3,}').hasMatch(line) && line.length <= 50) {
        return line;
      }
    }

    return null;
  }

  /// Dispose of the text recognizer
  void dispose() {
    _textRecognizer.close();
  }
}
