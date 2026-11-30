import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';

void main() {
  test('paginômetro aceita dados sem meta nem registro manual', () {
    const pages = ReadingPages(today: 42, dailyTotal: false);
    expect(pages.today, 42);
    expect(pages.goal, isNull);
    expect(pages.manualToday, isNull);
    expect(pages.dailyTotal, isFalse);
  });
}
