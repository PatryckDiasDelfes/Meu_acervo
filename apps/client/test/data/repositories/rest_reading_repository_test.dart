import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/reading/data/datasources/reading_remote_datasource.dart';
import 'package:meu_acervo/features/reading/data/repositories/rest_reading_repository.dart';

import 'rest_reading_repository_test.mocks.dart';

@GenerateMocks([ReadingRemoteDataSource])
void main() {
  late MockReadingRemoteDataSource datasource;
  late RestReadingRepository repository;

  setUp(() {
    datasource = MockReadingRemoteDataSource();
    repository = RestReadingRepository(datasource);
  });

  test('converte JSON válido em ReadingPages', () async {
    when(datasource.loadPages(any)).thenAnswer(
      (_) async => {
        'today': 42,
        'goal': 100,
        'manualToday': null,
        'dailyTotal': false,
      },
    );

    final result = await repository.loadPages('2026-11-30');

    expect(result.today, 42);
    expect(result.goal, 100);
    expect(result.manualToday, isNull);
    expect(result.dailyTotal, isFalse);
  });

  test('classifica falha de conexão', () async {
    when(datasource.loadPages(any)).thenThrow(
      const LibraryFailure('Sem conexão.', kind: LibraryFailureKind.network),
    );
    await expectLater(
      repository.loadPages('2026-11-30'),
      throwsA(isA<NetworkFailure>()),
    );
  });
}
