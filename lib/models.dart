enum RecallRating {
  know,
  vague,
  forget,
}

enum StudyOrderMode {
  important,
  random,
  sequential,
}

enum StudyQuizMode {
  quiz,
  flashcard,
}

class WordBookMeta {
  const WordBookMeta({
    required this.id,
    required this.name,
    required this.description,
    required this.assetPath,
  });

  final String id;
  final String name;
  final String description;
  final String assetPath;
}

class WordEntry {
  const WordEntry({
    required this.id,
    required this.bookId,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.example,
    required this.exampleCn,
  });

  final int id;
  final String bookId;
  final String word;
  final String phonetic;
  final String meaning;
  final String example;
  final String exampleCn;

  /// Heuristic exam importance level (3 = 核心必考, 2 = 高频重点, 1 = 常考基础).
  /// Based on multi-part-of-speech / polysemy richness and word length/frequency cues.
  int get importanceLevel {
    final posMatches = RegExp(r'\b(?:n|v|vt|vi|adj|adv|prep|conj)\.')
        .allMatches(meaning)
        .length;
    final senseCount = meaning.split(RegExp(r'[；;，,]')).length;
    if (posMatches >= 2 || senseCount >= 4 || (word.length <= 7 && senseCount >= 3)) {
      return 3;
    }
    if (senseCount >= 2 || example.isNotEmpty) {
      return 2;
    }
    return 1;
  }

  String get importanceLabel => switch (importanceLevel) {
        3 => '核心必考',
        2 => '高频重点',
        _ => '基础常考',
      };

  factory WordEntry.fromMap(Map<String, Object?> map) {
    return WordEntry(
      id: map['id'] as int,
      bookId: map['book_id'] as String,
      word: map['word'] as String,
      phonetic: (map['phonetic'] as String?) ?? '',
      meaning: (map['meaning'] as String?) ?? '',
      example: (map['example'] as String?) ?? '',
      exampleCn: (map['example_cn'] as String?) ?? '',
    );
  }
}

class WordProgress {
  const WordProgress({
    required this.wordId,
    required this.stage,
    required this.nextReviewDate,
    required this.lastStudiedDate,
    required this.reviewCount,
  });

  final int wordId;
  final int stage;
  final String nextReviewDate;
  final String lastStudiedDate;
  final int reviewCount;

  factory WordProgress.fromMap(Map<String, Object?> map) {
    return WordProgress(
      wordId: map['word_id'] as int,
      stage: map['stage'] as int,
      nextReviewDate: map['next_review_date'] as String,
      lastStudiedDate: map['last_studied_date'] as String,
      reviewCount: map['review_count'] as int,
    );
  }
}

class DailyRecord {
  const DailyRecord({
    required this.dateKey,
    required this.studiedCount,
    required this.reviewedCount,
    required this.checkedIn,
    this.note = '',
  });

  final String dateKey;
  final int studiedCount;
  final int reviewedCount;
  final bool checkedIn;
  final String note;

  int get totalCount => studiedCount + reviewedCount;

  factory DailyRecord.fromMap(Map<String, Object?> map) {
    return DailyRecord(
      dateKey: map['date_key'] as String,
      studiedCount: (map['studied_count'] as int?) ?? 0,
      reviewedCount: (map['reviewed_count'] as int?) ?? 0,
      checkedIn: ((map['checked_in'] as int?) ?? 0) == 1,
      note: (map['note'] as String?) ?? '',
    );
  }
}

String formatDateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}
