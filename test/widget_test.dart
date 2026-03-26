import 'package:flutter_test/flutter_test.dart';
import 'package:prompt_translator/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PromptTranslatorApp());
    expect(find.text('Prompt Translator'), findsOneWidget);
  });
}
