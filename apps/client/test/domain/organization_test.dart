import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/loans/domain/entities/organization.dart';

void main() {
  test('empréstimo sem prazo mantém os dados da conta proprietária', () {
    const loan = Loan(
      id: 'loan',
      title: 'Horizonte',
      edition: 'Volume 1',
      state: 'pending_receipt',
      isLender: true,
    );
    expect(loan.dueAt, isNull);
    expect(loan.isLender, isTrue);
    expect(loan.state, 'pending_receipt');
  });
}
