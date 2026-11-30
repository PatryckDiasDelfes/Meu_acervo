import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/loans/domain/entities/organization.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

class CreateLoanUseCase {
  const CreateLoanUseCase(this._repository);
  final OrganizationRepository _repository;

  static final _accountCode = RegExp(
    r'^[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$',
  );

  Future<CopyLocation> call({
    required String loanId,
    required String acervoId,
    required String copyId,
    required String borrowerId,
    required DateTime? dueAt,
  }) async {
    final recipient = borrowerId.trim();
    if (!_accountCode.hasMatch(recipient)) {
      throw const ValidationFailure('Informe um código de conta válido.');
    }
    await _repository.createLoan(loanId, copyId, recipient, dueAt);
    return _repository.loadCopyLocation(acervoId, copyId);
  }
}
