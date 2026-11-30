import 'package:meu_acervo/features/loans/domain/entities/organization.dart';

abstract interface class OrganizationRepository {
  Future<List<Shelf>> loadShelves(String acervoId);
  Future<CopyLocation> loadCopyLocation(String acervoId, String copyId);
  Future<CopyLocation> moveCopy(
    String acervoId,
    String copyId,
    String shelfId,
    String? expectedShelfId,
  );
  Future<Shelf> createShelf(String acervoId, String shelfId, String name);
  Future<void> createLoan(
    String loanId,
    String copyId,
    String borrowerId,
    DateTime? dueAt,
  );
  Future<List<Loan>> loadLoans();
  Future<List<LoanNotification>> loadLoanNotifications();
  Future<void> updateLoanState(String loanId, String action);
  Future<void> markNotificationRead(String notificationId);
  Future<Mascot> loadMascot();
  Future<Mascot> equipReward(String? rewardId);
}
