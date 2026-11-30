import '../../domain/contributions.dart';
import '../../domain/library.dart';
import '../datasources/contributions_remote_datasource.dart';
import '../rest_library_repository.dart';

class RestContributionsRepository implements ContributionsRepository {
  RestContributionsRepository(this._dataSource);
  final ContributionsRemoteDataSource _dataSource;

  @override
  Future<Edition> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    try {
      final data = await _dataSource.submitEdition(
        workId: workId,
        editionId: editionId,
        title: title,
        category: category.name,
        label: label,
        publisher: publisher,
        isbn: isbn,
      );
      return RestLibraryRepository.decodeEdition(data);
    } catch (e) {
      throw ContributionFailure(
        e is LibraryFailure ? e.message : e.toString(),
      );
    }
  }

  @override
  Future<void> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    try {
      await _dataSource.submitCorrection(
        workId: workId,
        editionId: editionId,
        title: title,
        category: category.name,
        label: label,
        publisher: publisher,
        isbn: isbn,
      );
    } catch (e) {
      throw ContributionFailure(
        e is LibraryFailure ? e.message : e.toString(),
      );
    }
  }
}
