import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';

void main() {
  testWidgets('exibe o registro do dia com campos opcionais ausentes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageMeter(pages: ReadingPages(today: 7, dailyTotal: false)),
        ),
      ),
    );

    expect(find.text('7 páginas hoje'), findsOneWidget);
    expect(find.text('Meta diária opcional'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exibe a meta atingida e o histórico da API', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageMeter(
            pages: ReadingPages(
              today: 12,
              goal: 10,
              dailyTotal: false,
              history: [ReadingDayEntry(day: '2026-12-02', pages: 12)],
            ),
            showHistory: true,
          ),
        ),
      ),
    );

    expect(find.text('Meta de 10 páginas alcançada!'), findsOneWidget);
    expect(find.text('Últimos 7 dias'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
