import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/social/data/datasources/social_remote_datasource.dart';
import 'package:meu_acervo/features/social/data/repositories/rest_social_repository.dart';

import 'rest_social_repository_test.mocks.dart';

@GenerateMocks([SocialRemoteDataSource])
void main() {
  late MockSocialRemoteDataSource datasource;
  late RestSocialRepository repository;

  setUp(() {
    datasource = MockSocialRemoteDataSource();
    repository = RestSocialRepository(datasource);
  });

  test('converte feed e cursor', () async {
    when(datasource.loadFeed(any, followingOnly: true)).thenAnswer(
      (_) async => {
        'items': [
          {
            'id': 'p',
            'author': 'Ana',
            'authorId': 'a',
            'caption': 'Leitura',
            'kind': 'manual',
            'visibility': 'private',
            'own': true,
          },
        ],
        'nextOffset': 10,
      },
    );

    final result = await repository.loadFeed(0, followingOnly: true);

    expect(result.items.single.caption, 'Leitura');
    expect(result.items.single.likeCount, 0);
    expect(result.nextOffset, 10);
  });

  test('mapeia HTTP 403 sem depender do idioma da mensagem', () async {
    when(datasource.loadFeed(any))
        .thenThrow(const LibraryFailure('Forbidden', statusCode: 403));
    await expectLater(
      repository.loadFeed(0),
      throwsA(isA<PermissionFailure>()),
    );
  });
}
