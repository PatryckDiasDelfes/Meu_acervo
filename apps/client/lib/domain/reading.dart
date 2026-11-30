class ReadingWork {
  const ReadingWork({required this.id, required this.title});
  final String id;
  final String title;
}

class ReadingProgress {
  const ReadingProgress({
    required this.volumes,
    required this.chapters,
  });
  final List<ReadingVolume> volumes;
  final List<ReadingChapter> chapters;
}

class ReadingVolume {
  const ReadingVolume({
    required this.id,
    required this.label,
    required this.edition,
    required this.completed,
  });
  final String id;
  final String label;
  final String edition;
  final bool completed;
}

class ReadingChapter {
  const ReadingChapter({
    required this.id,
    required this.label,
    this.pages,
    required this.read,
  });
  final String id;
  final String label;
  final int? pages;
  final bool read;
}

class ReadingPages {
  const ReadingPages({
    required this.today,
    this.goal,
    this.manualToday,
    required this.dailyTotal,
    this.history,
  });
  final int today;
  final int? goal;
  final int? manualToday;
  final bool dailyTotal;
  final List<ReadingDayEntry>? history;
}

class ReadingDayEntry {
  const ReadingDayEntry({required this.day, required this.pages});
  final String day;
  final int pages;
}

class ReadingFailure implements Exception {
  const ReadingFailure(this.message);
  final String message;
}

abstract interface class ReadingRepository {
  Future<Map<String, String>> searchWorks(String query);
  Future<ReadingProgress> loadProgress(String workId);
  Future<ReadingPages> loadPages(String day);
  Future<void> markChapters(
    String workId,
    List<String> chapterIds,
    bool read,
    String day,
  );
  Future<void> markVolume(String volumeId, bool read, String day);
  Future<void> markRange(
    String workId,
    String firstChapterId,
    String lastChapterId,
    bool read,
    String day,
  );
  Future<void> registerManualPages(
    String day,
    int pages,
    bool dailyTotal,
  );
  Future<void> setDailyGoal(int pages);
  Future<void> registerReread(String chapterId, String day, bool recorded);
  Future<bool> checkPremium();
}
