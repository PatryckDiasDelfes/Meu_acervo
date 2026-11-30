import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

import 'social_controller_test.mocks.dart';

@GenerateMocks([SocialRepository])
void main() {
  test('expõe mensagem da falha e volta a aceitar operações', () async {
    final repository = MockSocialRepository();
    final controller = SocialController(repository);
    addTearDown(controller.dispose);
    when(repository.loadFeed(0, followingOnly: false))
        .thenThrow(const NetworkFailure());

    await controller.load();

    expect(controller.message, const NetworkFailure().message);
    expect(controller.busy, isFalse);
  });
}
