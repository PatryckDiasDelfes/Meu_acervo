class ReadingWork {
  const ReadingWork({required this.id, required this.title});
  final String id;
  final String title;
}

class ReadingProgress {
  const ReadingProgress({required this.volumes, required this.chapters});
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
