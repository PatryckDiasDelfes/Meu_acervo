import 'library.dart';

class ContributionFailure implements Exception {
  const ContributionFailure(this.message);
  final String message;
}

abstract interface class ContributionsRepository {
  Future<Edition> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  });

  Future<void> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  });
}
