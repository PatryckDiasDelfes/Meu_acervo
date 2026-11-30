import '../acervo_api.dart';

class OrganizationRemoteDataSource {
  OrganizationRemoteDataSource(this._api);
  final AcervoApi _api;

  Future<List<dynamic>> loadShelves(String acervoId) async {
    return await _api.request('collection/acervos/$acervoId/shelves')
        as List<dynamic>;
  }

  Future<Map<String, dynamic>> loadCopyLocation(
    String acervoId,
    String copyId,
  ) async {
    return await _api.request(
      'collection/acervos/$acervoId/copies/$copyId/location',
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> moveCopy(
    String acervoId,
    String copyId,
    String shelfId,
    String? expectedShelfId,
  ) async {
    return await _api.request(
      'collection/acervos/$acervoId/copies/$copyId/location',
      body: {'shelfId': shelfId, 'expectedShelfId': expectedShelfId},
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createShelf(
    String acervoId,
    String shelfId,
    String name,
  ) async {
    return await _api.request(
      'collection/acervos/$acervoId/shelves/$shelfId',
      body: {'name': name},
    ) as Map<String, dynamic>;
  }

  Future<void> createLoan(
    String loanId,
    String copyId,
    String borrowerId,
    String? dueAt,
  ) async {
    await _api.request(
      'loans/$loanId',
      body: {
        'borrowerId': borrowerId,
        'copyId': copyId,
        if (dueAt != null) 'dueAt': dueAt,
      },
    );
  }

  Future<List<dynamic>> loadLoans() async {
    return await _api.request('loans') as List<dynamic>;
  }

  Future<List<dynamic>> loadLoanNotifications() async {
    return await _api.request('loans/notifications') as List<dynamic>;
  }

  Future<void> updateLoanState(String loanId, String action) async {
    await _api.request('loans/$loanId/state', body: {'action': action});
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _api.request('loans/notifications/$notificationId', body: const {});
  }

  Future<Map<String, dynamic>> loadMascot() async {
    return await _api.request('mascot', body: const {}) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> equipReward(String? rewardId) async {
    return await _api.request(
      'mascot/equipment',
      body: {'rewardId': rewardId},
    ) as Map<String, dynamic>;
  }
}
