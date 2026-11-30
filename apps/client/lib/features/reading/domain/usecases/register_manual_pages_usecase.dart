import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';

class RegisterManualPagesUseCase {
  const RegisterManualPagesUseCase(this._repository);
  final ReadingRepository _repository;

  Future<ReadingPages> call(String day, int pageCount, bool dailyTotal) async {
    await _repository.registerManualPages(day, pageCount, dailyTotal);
    return _repository.loadPages(day);
  }
}
