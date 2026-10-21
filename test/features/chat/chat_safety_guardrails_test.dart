import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/features/chat/domain/services/chat_safety_guardrails.dart';

void main() {
  test('removes a standalone disclaimer paragraph from responses', () {
    const response = 'The dessert looks delicious.\n\n'
        '**Disclaimer:** I am an AI, not a doctor. '
        'Please consult a healthcare professional.';

    expect(ChatSafetyGuardrails.apply(response), 'The dessert looks delicious.');
  });

  test('leaves ordinary assistant responses unchanged', () {
    const response = 'Try adding a short walk after lunch and keep a note of symptoms.';

    expect(ChatSafetyGuardrails.apply(response), response);
  });
}
