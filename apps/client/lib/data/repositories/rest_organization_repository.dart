import '../../domain/library.dart';
import '../../domain/organization.dart';
import '../datasources/organization_remote_datasource.dart';

class RestOrganizationRepository implements OrganizationRepository {
  RestOrganizationRepository(this._dataSource);
  final OrganizationRemoteDataSource _dataSource;

  @override
  Future<List<Shelf>> loadShelves(String acervoId) async {
    try {
      final data = await _dataSource.loadShelves(acervoId);
      return data.map((item) {
        final s = item as Map<String, dynamic>;
        return Shelf(id: s['id'] as String, name: s['name'] as String);
      }).toList();
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<CopyLocation> loadCopyLocation(
    String acervoId,
    String copyId,
  ) async {
    try {
      final data = await _dataSource.loadCopyLocation(acervoId, copyId);
      return _decodeLocation(data);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<CopyLocation> moveCopy(
    String acervoId,
    String copyId,
    String shelfId,
    String? expectedShelfId,
  ) async {
    try {
      final data = await _dataSource.moveCopy(
        acervoId,
        copyId,
        shelfId,
        expectedShelfId,
      );
      return _decodeLocation(data);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<Shelf> createShelf(
    String acervoId,
    String shelfId,
    String name,
  ) async {
    try {
      final data = await _dataSource.createShelf(acervoId, shelfId, name);
      return Shelf(id: data['id'] as String, name: data['name'] as String);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<void> createLoan(
    String loanId,
    String copyId,
    String borrowerId,
    DateTime? dueAt,
  ) async {
    try {
      final dueAtStr = dueAt == null
          ? null
          : DateTime(
              dueAt.year,
              dueAt.month,
              dueAt.day,
              23,
              59,
              59,
              999,
            ).toUtc().toIso8601String();
      await _dataSource.createLoan(loanId, copyId, borrowerId, dueAtStr);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<List<Loan>> loadLoans() async {
    try {
      final data = await _dataSource.loadLoans();
      return data.map((item) {
        final l = item as Map<String, dynamic>;
        final rawDate = l['dueAt'] as String?;
        return Loan(
          id: l['id'] as String,
          title: l['title'] as String,
          edition: l['edition'] as String,
          state: l['state'] as String,
          isLender: l['isLender'] as bool,
          dueAt: rawDate == null
              ? null
              : DateTime.tryParse(rawDate)?.toLocal(),
        );
      }).toList();
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<List<LoanNotification>> loadLoanNotifications() async {
    try {
      final data = await _dataSource.loadLoanNotifications();
      return data.map((item) {
        final n = item as Map<String, dynamic>;
        return LoanNotification(
          id: n['id'] as String,
          title: n['title'] as String,
          kind: n['kind'] as String,
          read: n['read'] as bool,
        );
      }).toList();
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<void> updateLoanState(String loanId, String action) async {
    try {
      await _dataSource.updateLoanState(loanId, action);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    try {
      await _dataSource.markNotificationRead(notificationId);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<Mascot> loadMascot() async {
    try {
      final data = await _dataSource.loadMascot();
      return _decodeMascot(data);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  @override
  Future<Mascot> equipReward(String? rewardId) async {
    try {
      final data = await _dataSource.equipReward(rewardId);
      return _decodeMascot(data);
    } catch (e) {
      throw OrganizationFailure(_mapError(e));
    }
  }

  CopyLocation _decodeLocation(Map<String, dynamic> data) {
    final shelfData = data['shelf'] as Map<String, dynamic>?;
    return CopyLocation(
      shelf: shelfData == null
          ? null
          : Shelf(
              id: shelfData['id'] as String,
              name: shelfData['name'] as String,
            ),
      loaned: data['loaned'] as bool? ?? false,
    );
  }

  Mascot _decodeMascot(Map<String, dynamic> data) {
    return Mascot(
      name: data['name'] as String,
      breed: data['breed'] as String,
      coat: data['coat'] as String,
      personality: data['personality'] as String,
      xp: (data['xp'] as num?)?.toInt() ?? 0,
      level: (data['level'] as num?)?.toInt() ?? 1,
      xpPerLevel: (data['xpPerLevel'] as num?)?.toInt() ?? 100,
      equippedReward: data['equippedReward'] as String?,
      rewards: (data['rewards'] as List<dynamic>).map((item) {
        final r = item as Map<String, dynamic>;
        return MascotReward(
          id: r['id'] as String,
          name: r['name'] as String,
          level: (r['level'] as num).toInt(),
          unlocked: r['unlocked'] == true,
        );
      }).toList(),
    );
  }

  String _mapError(Object e) =>
      e is LibraryFailure ? e.message : e.toString();
}
