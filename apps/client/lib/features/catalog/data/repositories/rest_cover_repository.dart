import 'dart:typed_data';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

class RestCoverRepository implements CoverRepository {
  RestCoverRepository(this._api);

  final AcervoApi _api;

  @override
  Future<Uint8List?> load(String editionId) async => await _api.request(
    'catalog/editions/$editionId/cover',
    bytes: true,
    acceptMissing: true,
  ) as Uint8List?;
}
