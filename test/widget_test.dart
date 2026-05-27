import 'package:flutter_test/flutter_test.dart';
import 'package:eduquiz_pro/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const EduQuizApp());

    // Verify that the welcome screen displays properly with empty state.
    expect(find.text('Testix'), findsOneWidget);
    expect(find.text('Нет созданных опросов'), findsOneWidget);
    expect(find.text('Создать опрос'), findsOneWidget);
    expect(find.text('Импорт файла'), findsOneWidget);
  });
}
