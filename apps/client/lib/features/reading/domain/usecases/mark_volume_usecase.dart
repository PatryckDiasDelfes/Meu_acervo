import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';

class MarkVolumeUseCase {
  const MarkVolumeUseCase(this._repository);
  final ReadingRepository _repository;

  Future<({ReadingProgress progress, ReadingPages pages})> call({
    required String workId,
    required String volumeId,
    required bool read,
    required String day,
  }) async {
    await _repository.markVolume(volumeId, read, day);
    final progress = await _repository.loadProgress(workId);
    final pages = await _repository.loadPages(day);
    return (progress: progress, pages: pages);
  }
}
