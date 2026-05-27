import 'dart:convert';
import 'dart:typed_data';
import 'package:docx_to_text/docx_to_text.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/question.dart';

class QuestionParser {
  /// Decodes binary bytes into a string with proper UTF-8 and Latin-1 support.
  static String decodeBytesToText(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      try {
        return latin1.decode(bytes);
      } catch (_) {
        return String.fromCharCodes(bytes);
      }
    }
  }

  /// Parses questions from a plain text block.
  /// Format rules:
  /// - Questions are separated by blank lines.
  /// - The first line in a block is the question text.
  /// - The subsequent lines are answers.
  /// - The correct answer is marked with a `#` symbol.
  static List<Question> parseFromText(String text) {
    // Split by newlines and trim whitespace
    final lines = text.split('\n').map((l) => l.trim()).toList();
    
    List<Question> parsedQuestions = [];
    int questionId = 10000; // High range for custom questions to avoid ID conflict
    
    String? activeQuestionText;
    List<String> activeOptions = [];
    
    void finalizeActiveQuestion() {
      if (activeQuestionText == null) return;
      final qText = activeQuestionText!.trim();
      if (qText.isEmpty) return;
      
      // Filter out empty lines inside the options
      final optionLines = activeOptions.where((line) => line.isNotEmpty).toList();
      
      if (optionLines.isNotEmpty) {
        List<Option> options = [];
        bool hasCorrect = false;
        
        for (var optLine in optionLines) {
          bool isCorrect = false;
          String cleanOptText = optLine;
          
          final startsWithHash = optLine.startsWith('#');
          final endsWithHash = optLine.endsWith('#');
          
          if (startsWithHash || endsWithHash) {
            isCorrect = true;
            hasCorrect = true;
            if (startsWithHash && endsWithHash) {
              cleanOptText = optLine.substring(1, optLine.length - 1).trim();
            } else if (startsWithHash) {
              cleanOptText = optLine.substring(1).trim();
            } else {
              cleanOptText = optLine.substring(0, optLine.length - 1).trim();
            }
          }
          
          if (cleanOptText.isNotEmpty) {
            options.add(Option(
              text: cleanOptText,
              isCorrect: isCorrect,
            ));
          }
        }
        
        // If options are valid, add the question
        if (options.isNotEmpty) {
          // If no option had '#', default the first option as correct
          if (!hasCorrect) {
            options[0] = Option(text: options[0].text, isCorrect: true);
          }
          
          parsedQuestions.add(Question(
            id: questionId++,
            text: qText,
            options: options,
          ));
        }
      }
      
      activeQuestionText = null;
      activeOptions.clear();
    }
    
    for (var line in lines) {
      if (line.isEmpty) {
        // Empty line acts as a separator/finalizer
        finalizeActiveQuestion();
        continue;
      }
      
      // Check if the line ends with a question indicator (?, :, .., _, …)
      final isQuestionLine = line.endsWith('?') ||
                            line.endsWith(':') ||
                            line.endsWith('..') ||
                            line.endsWith('_') ||
                            line.endsWith('…');
      
      if (isQuestionLine) {
        if (activeQuestionText != null) {
          if (activeOptions.isEmpty) {
            // Multi-line question: if we have a question text but no options yet,
            // append this line to the existing question text
            activeQuestionText = '$activeQuestionText $line';
          } else {
            // New question: we already have an active question AND some options,
            // so this line starts a new question. Finalize the current one.
            finalizeActiveQuestion();
            activeQuestionText = line;
          }
        } else {
          // Start a new question
          activeQuestionText = line;
        }
      } else {
        // Line does not end with '?'
        if (activeQuestionText == null) {
          // If we don't have an active question, the first non-empty line becomes the question
          activeQuestionText = line;
        } else {
          // Otherwise, it is treated as an option
          activeOptions.add(line);
        }
      }
    }
    
    // Finalize the last question
    finalizeActiveQuestion();
    
    return parsedQuestions;
  }
  
  /// High-level function to handle parsing based on file extension
  static Future<List<Question>> parseFile(String fileName, Uint8List bytes) async {
    final extension = fileName.split('.').last.toLowerCase();
    String extractedText = '';
    
    if (extension == 'docx') {
      extractedText = docxToText(bytes);
    } else if (extension == 'pdf') {
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      extractedText = PdfTextExtractor(document).extractText();
      document.dispose();
    } else if (extension == 'txt') {
      extractedText = decodeBytesToText(bytes);
    } else if (extension == 'doc') {
      // Fallback for older .doc binary files
      extractedText = _extractTextFromDocBinary(bytes);
    } else {
      throw Exception('Неподдерживаемый формат файла: $extension. Используйте doc, docx, pdf или txt.');
    }
    
    if (extractedText.trim().isEmpty) {
      throw Exception('Файл пуст или не удалось извлечь текст.');
    }
    
    final questions = parseFromText(extractedText);
    if (questions.isEmpty) {
      throw Exception(
        'Вопросы не найдены. Убедитесь, что файл оформлен правильно:\n'
        '- Вопрос на отдельной строке\n'
        '- Варианты ответов на следующих строках\n'
        '- Символ # возле правильного ответа\n'
        '- Блоки разделены пустой строкой'
      );
    }
    
    return questions;
  }
  
  /// Helper to extract printable/readable characters from legacy binary .doc files
  static String _extractTextFromDocBinary(Uint8List bytes) {
    final buffer = StringBuffer();
    List<int> tempWord = [];
    
    for (int i = 0; i < bytes.length; i++) {
      final byte = bytes[i];
      // Keep basic printable ASCII, Russian Cyrillic (Windows-1251 range), newlines, and spaces
      final isPrintableAscii = byte >= 32 && byte <= 126;
      final isCyrillicCp1251 = byte >= 192 && byte <= 255 || byte == 168 || byte == 184; // Cyrillic letters
      final isWhitespace = byte == 10 || byte == 13 || byte == 9;
      
      if (isPrintableAscii || isCyrillicCp1251 || isWhitespace) {
        tempWord.add(byte);
      } else {
        if (tempWord.length >= 3) {
          // Try to decode as Windows-1251 or Fallback
          try {
            buffer.write(_decodeWindows1251OrAscii(tempWord));
          } catch (_) {
            buffer.write(String.fromCharCodes(tempWord));
          }
          buffer.write(' ');
        }
        tempWord.clear();
      }
    }
    
    if (tempWord.length >= 3) {
      buffer.write(String.fromCharCodes(tempWord));
    }
    
    return buffer.toString();
  }
  
  /// Quick conversion helper for legacy Windows-1251 Cyrillic bytes
  static String _decodeWindows1251OrAscii(List<int> bytes) {
    final chars = <int>[];
    for (var byte in bytes) {
      if (byte >= 192 && byte <= 255) {
        // Map CP1251 Cyrillic characters to Unicode range
        chars.add(byte + 848);
      } else if (byte == 168) {
        chars.add(1025); // Ё
      } else if (byte == 184) {
        chars.add(1105); // ё
      } else {
        chars.add(byte);
      }
    }
    return String.fromCharCodes(chars);
  }
}
