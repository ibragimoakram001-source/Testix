import 'package:flutter_test/flutter_test.dart';
import 'package:eduquiz_pro/utils/question_parser.dart';

void main() {
  group('QuestionParser Tests', () {
    test('Parses questions separated by blank lines (classic format)', () {
      const text = '''
Столица Франции
Париж#
Лондон

Столица Германии
Берлин#
Мюнхен
''';
      final questions = QuestionParser.parseFromText(text);
      expect(questions.length, 2);
      expect(questions[0].text, 'Столица Франции');
      expect(questions[0].options[0].text, 'Париж');
      expect(questions[0].options[0].isCorrect, true);
      expect(questions[1].text, 'Столица Германии');
    });

    test('Parses questions separated by question marks without blank lines', () {
      const text = '''
Какая столица Франции?
Париж#
Лондон
Какая столица Германии?
Берлин#
Мюнхен
''';
      final questions = QuestionParser.parseFromText(text);
      expect(questions.length, 2);
      expect(questions[0].text, 'Какая столица Франции?');
      expect(questions[0].options[0].text, 'Париж');
      expect(questions[0].options[0].isCorrect, true);
      expect(questions[1].text, 'Какая столица Германии?');
    });

    test('Parses multi-line questions ending with question mark', () {
      const text = '''
Какая столица
у Франции?
Париж#
Лондон
''';
      final questions = QuestionParser.parseFromText(text);
      expect(questions.length, 1);
      expect(questions[0].text, 'Какая столица у Франции?');
      expect(questions[0].options.length, 2);
    });

    test('Parses questions ending with dots or colons without blank lines', () {
      const text = '''
Столица Франции - это ........
Париж#
Лондон
Укажите столицу Германии:
Берлин#
Мюнхен
''';
      final questions = QuestionParser.parseFromText(text);
      expect(questions.length, 2);
      expect(questions[0].text, 'Столица Франции - это ........');
      expect(questions[0].options[0].text, 'Париж');
      expect(questions[0].options[0].isCorrect, true);
      expect(questions[1].text, 'Укажите столицу Германии:');
    });

    test('Parses options with # at the beginning or end, and preserves # in the middle', () {
      const text = '''
Какое число является номером #1?
#Первое
Второе#
Номер #3
''';
      final questions = QuestionParser.parseFromText(text);
      expect(questions.length, 1);
      expect(questions[0].text, 'Какое число является номером #1?');
      expect(questions[0].options[0].text, 'Первое');
      expect(questions[0].options[0].isCorrect, true);
      expect(questions[0].options[1].text, 'Второе');
      expect(questions[0].options[1].isCorrect, true);
      expect(questions[0].options[2].text, 'Номер #3');
      expect(questions[0].options[2].isCorrect, false);
    });
  });
}
