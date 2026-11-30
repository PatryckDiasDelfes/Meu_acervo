import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

import 'library_controller_test.mocks.dart';

@GenerateMocks([LibraryRepository])
void main() {
  test('seleciona o primeiro acervo e carrega os exemplares', () async {
    final repository = MockLibraryRepository();
    final controller = LibraryController(repository);
    addTearDown(controller.dispose);
    const acervo = Acervo(id: 'acervo', name: 'Estante');
    when(repository.acervos()).thenAnswer((_) async => [acervo]);
    when(repository.copies(acervo.id, null, 0))
        .thenAnswer((_) async => const LibraryPage(items: []));

    await controller.loadAcervos();

    expect(controller.selected, acervo);
    expect(controller.collection?.items, isEmpty);
    verify(repository.copies(acervo.id, null, 0)).called(1);
  });
}
