import 'dart:typed_data';

abstract interface class CoverRepository {
  Future<Uint8List?> load(String editionId);
}
