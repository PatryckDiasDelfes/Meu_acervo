import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';

class MarkChaptersUseCase {
  const MarkChaptersUseCase(this._repository);
  final ReadingRepository _repository;

  Future<({ReadingProgress progress, ReadingPages pages})> call({
    required String workId,
    required List<String> chapterIds,
    required bool read,
    required String day,
  }) async {
    await _repository.markChapters(workId, chapterIds, read, day);
    final progress = await _repository.loadProgress(workId);
    final pages = await _repository.loadPages(day);
    return (progress: progress, pages: pages);
  }
}
