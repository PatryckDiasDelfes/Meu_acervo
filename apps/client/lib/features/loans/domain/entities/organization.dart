class Shelf {
  const Shelf({required this.id, required this.name});
  final String id;
  final String name;
}

class CopyLocation {
  const CopyLocation({this.shelf, required this.loaned});
  final Shelf? shelf;
  final bool loaned;
}

class Loan {
  const Loan({
    required this.id,
    required this.title,
    required this.edition,
    required this.state,
    required this.isLender,
    this.dueAt,
  });
  final String id;
  final String title;
  final String edition;
  final String state;
  final bool isLender;
  final DateTime? dueAt;
}

class LoanNotification {
  const LoanNotification({
    required this.id,
    required this.title,
    required this.kind,
    required this.read,
  });
  final String id;
  final String title;
  final String kind;
  final bool read;
}

class MascotReward {
  const MascotReward({
    required this.id,
    required this.name,
    required this.level,
    required this.unlocked,
  });
  final String id;
  final String name;
  final int level;
  final bool unlocked;
}

class Mascot {
  const Mascot({
    required this.name,
    required this.breed,
    required this.coat,
    required this.personality,
    required this.xp,
    required this.level,
    required this.xpPerLevel,
    this.equippedReward,
    required this.rewards,
  });
  final String name;
  final String breed;
  final String coat;
  final String personality;
  final int xp;
  final int level;
  final int xpPerLevel;
  final String? equippedReward;
  final List<MascotReward> rewards;
}
