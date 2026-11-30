import 'package:meu_acervo/features/loans/domain/entities/organization.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

class UpdateLoanStateUseCase {
  const UpdateLoanStateUseCase(this._repository);
  final OrganizationRepository _repository;

  Future<({List<Loan> loans, List<LoanNotification> notifications})> call(
    String loanId,
    String action,
  ) async {
    await _repository.updateLoanState(loanId, action);
    final results = await Future.wait([
      _repository.loadLoans(),
      _repository.loadLoanNotifications(),
    ]);
    return (
      loans: results[0] as List<Loan>,
      notifications: results[1] as List<LoanNotification>,
    );
  }
}
