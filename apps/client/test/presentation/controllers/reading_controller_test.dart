import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/presentation/controllers/reading_controller.dart';

import 'reading_controller_test.mocks.dart';

@GenerateMocks([ReadingRepository])
void main() {
  test(
    'marca capítulos e recarrega progresso e paginômetro na ordem',
    () async {
      final repository = MockReadingRepository();
      final controller = ReadingController(repository)..workId = 'work';
      addTearDown(controller.dispose);
      controller.selectedDate = DateTime(2026, 11, 30);
      const day = '2026-11-30';
      const progress = ReadingProgress(volumes: [], chapters: []);
      const pages = ReadingPages(today: 42, dailyTotal: false);
      when(repository.markChapters('work', ['chapter'], true, day))
          .thenAnswer((_) async {});
      when(repository.loadProgress('work')).thenAnswer((_) async => progress);
      when(repository.loadPages(day)).thenAnswer((_) async => pages);

      await controller.markChapters(['chapter'], true);

      verifyInOrder([
        repository.markChapters('work', ['chapter'], true, day),
        repository.loadProgress('work'),
        repository.loadPages(day),
      ]);
      expect(controller.progress, progress);
      expect(controller.pages, pages);
      expect(controller.busy, isFalse);
    },
  );
}
