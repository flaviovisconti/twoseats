import 'package:cinemapp_mobile/utils/password_rules.dart';
import 'package:cinemapp_mobile/widgets/ui/password_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("la password va scritta due volte uguale e lunga almeno 8 caratteri", () {
    expect(passwordProblem("corta", "corta"), isNotNull);
    expect(passwordProblem("password123", "password124"), "Le due password non sono uguali.");
    expect(passwordProblem("password123", "password123"), isNull);
    // Mentre si scrive la seconda, l'errore compare solo se c'è già qualcosa di diverso
    expect(confirmFieldError("password123", ""), isNull);
    expect(confirmFieldError("password123", "pass"), isNotNull);
  });

  testWidgets("l'occhio mostra e nasconde la password", (tester) async {
    final controller = TextEditingController(text: "segreta123");
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PasswordField(controller: controller))));

    bool hidden() => tester.widget<TextField>(find.byType(TextField)).obscureText;

    expect(hidden(), isTrue);
    await tester.tap(find.byTooltip("Mostra la password"));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.byTooltip("Nascondi la password"));
    await tester.pump();
    expect(hidden(), isTrue);
  });
}
