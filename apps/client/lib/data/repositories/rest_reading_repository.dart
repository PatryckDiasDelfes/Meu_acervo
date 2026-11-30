import '../../domain/library.dart';
import '../../domain/reading.dart';
import '../datasources/reading_remote_datasource.dart';

class RestReadingRepository implements ReadingRepository {
  RestReadingRepository(this._dataSource);
  final ReadingRemoteDataSource _dataSource;

  @override
  Future<Map<String, String>> searchWorks(String query) async {
    try {
      return await _dataSource.searchWorks(query);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<ReadingProgress> loadProgress(String workId) async {
    try {
      final data = await _dataSource.loadProgress(workId);
      return ReadingProgress(
        volumes: (data['volumes'] as List<dynamic>).map((row) {
          final v = row as Map<String, dynamic>;
          return ReadingVolume(
            id: v['id'] as String,
            label: v['label'] as String,
            edition: v['edition'] as String,
            completed: v['completed'] as bool,
          );
        }).toList(),
        chapters: (data['chapters'] as List<dynamic>).map((row) {
          final c = row as Map<String, dynamic>;
          return ReadingChapter(
            id: c['id'] as String,
            label: c['label'] as String,
            pages: (c['pages'] as num?)?.toInt(),
            read: c['read'] as bool,
          );
        }).toList(),
      );
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<ReadingPages> loadPages(String day) async {
    try {
      final data = await _dataSource.loadPages(day);
      return ReadingPages(
        today: (data['today'] as num?)?.toInt() ?? 0,
        goal: (data['goal'] as num?)?.toInt(),
        manualToday: (data['manualToday'] as num?)?.toInt(),
        dailyTotal: data['dailyTotal'] == true,
      );
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> markChapters(
    String workId,
    List<String> chapterIds,
    bool read,
    String day,
  ) async {
    try {
      await _dataSource.markChapters(workId, chapterIds, read, day);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> markVolume(String volumeId, bool read, String day) async {
    try {
      await _dataSource.markVolume(volumeId, read, day);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> markRange(
    String workId,
    String firstChapterId,
    String lastChapterId,
    bool read,
    String day,
  ) async {
    try {
      await _dataSource.markRange(
        workId,
        firstChapterId,
        lastChapterId,
        read,
        day,
      );
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> registerManualPages(
    String day,
    int pages,
    bool dailyTotal,
  ) async {
    try {
      await _dataSource.registerManualPages(day, pages, dailyTotal);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> setDailyGoal(int pages) async {
    try {
      await _dataSource.setDailyGoal(pages);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<void> registerReread(
    String chapterId,
    String day,
    bool recorded,
  ) async {
    try {
      await _dataSource.registerReread(chapterId, day, recorded);
    } catch (e) {
      throw ReadingFailure(_mapError(e));
    }
  }

  @override
  Future<bool> checkPremium() => _dataSource.checkPremium();

  String _mapError(Object e) =>
      e is LibraryFailure ? e.message : e.toString();
}
