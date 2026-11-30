import '../reading.dart';

class RegisterManualPagesUseCase {
  const RegisterManualPagesUseCase(this._repository);
  final ReadingRepository _repository;

  Future<ReadingPages> call(String day, int pageCount, bool dailyTotal) async {
    await _repository.registerManualPages(day, pageCount, dailyTotal);
    return _repository.loadPages(day);
  }
}
