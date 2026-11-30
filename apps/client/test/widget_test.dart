import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/main.dart';

void main() {
  testWidgets('explica a configuração necessária quando o ambiente falta', (
    tester,
  ) async {
    await tester.pumpWidget(const SetupRequiredApp());

    expect(
      find.textContaining('Meu Acervo precisa da configuração'),
      findsOneWidget,
    );
  });
}
