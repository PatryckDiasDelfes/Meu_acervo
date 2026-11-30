import 'package:flutter/foundation.dart';

import '../../domain/organization.dart';

// ── CopyActions ──────────────────────────────────────────────────────────────

class CopyActionsController extends ChangeNotifier {
  CopyActionsController(this._repository, this._acervoId, this._copyId);
  final OrganizationRepository _repository;
  final String _acervoId;
  final String _copyId;

  List<Shelf> shelves = [];
  CopyLocation? location;
  String? selectedShelfId;
  bool busy = false;
  String? message;
  bool _disposed = false;

  Future<void> load() async {
    await _run(() async {
      shelves = await _repository.loadShelves(_acervoId);
      location = await _repository.loadCopyLocation(_acervoId, _copyId);
    });
  }

  Future<void> createShelf(String shelfId, String name) async {
    await _run(() async {
      final shelf = await _repository.createShelf(_acervoId, shelfId, name);
      shelves = [...shelves, shelf];
      selectedShelfId = shelf.id;
      message = 'Estante criada. Confirme se quiser mover este exemplar.';
    });
  }

  Future<bool> moveCopy() async {
    final dest = selectedShelfId;
    if (dest == null) return false;
    bool confirmed = false;
    await _run(() async {
      location = await _repository.moveCopy(
        _acervoId,
        _copyId,
        dest,
        location?.shelf?.id,
      );
      message = 'Estante atualizada.';
      confirmed = true;
    });
    return confirmed;
  }

  Future<void> createLoan(
    String loanId,
    String borrowerId,
    DateTime? dueAt,
  ) async {
    await _run(() async {
      await _repository.createLoan(loanId, _copyId, borrowerId, dueAt);
      await load();
      message = 'Empréstimo registrado. Aguardando confirmação de recebimento.';
    });
  }

  void selectShelf(String? id) {
    selectedShelfId = id;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy) return;
    busy = true;
    message = null;
    _safeNotify();
    try {
      await fn();
    } on OrganizationFailure catch (f) {
      message = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

// ── Loans ────────────────────────────────────────────────────────────────────

class LoansController extends ChangeNotifier {
  LoansController(this._repository);
  final OrganizationRepository _repository;

  List<Loan> loans = [];
  List<LoanNotification> notifications = [];
  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<void> load() async {
    if (busy) return;
    busy = true;
    error = null;
    _safeNotify();
    try {
      final results = await Future.wait([
        _repository.loadLoans(),
        _repository.loadLoanNotifications(),
      ]);
      loans = results[0] as List<Loan>;
      notifications = results[1] as List<LoanNotification>;
    } on OrganizationFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  Future<void> updateState(String loanId, String action) async {
    if (busy) return;
    busy = true;
    error = null;
    _safeNotify();
    try {
      await _repository.updateLoanState(loanId, action);
      await load();
    } on OrganizationFailure catch (f) {
      error = f.message;
      busy = false;
      _safeNotify();
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _repository.markNotificationRead(id);
      await load();
    } on OrganizationFailure catch (f) {
      error = f.message;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

// ── Mascot ───────────────────────────────────────────────────────────────────

class MascotController extends ChangeNotifier {
  MascotController(this._repository);
  final OrganizationRepository _repository;

  Mascot? mascot;
  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<void> load() async {
    busy = true;
    error = null;
    _safeNotify();
    try {
      mascot = await _repository.loadMascot();
    } on OrganizationFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  Future<void> equipReward(String? rewardId) async {
    busy = true;
    _safeNotify();
    try {
      mascot = await _repository.equipReward(rewardId);
    } on OrganizationFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
