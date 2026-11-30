import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';

void main() {
  test('feed vazio sem cursor encerra paginação', () {
    const page = SocialFeedPage(items: [], nextOffset: null);
    expect(page.items, isEmpty);
    expect(page.nextOffset, isNull);
  });
}
