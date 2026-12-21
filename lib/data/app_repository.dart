import 'dart:async';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models.dart';
import 'seed_loader.dart';

class AppRepository extends ChangeNotifier {
  static const List<int> _reviewIntervals = [1, 2, 4, 7, 15, 30];

  Database? _db;
  SharedPreferences? _prefs;

  bool _initialized = false;
  bool _loading = true;
  String _initHint = '正在准备词库…';

  String _currentBookId = 'cet4';
  int _dailyGoal = 20;
  ThemeMode _themeMode = ThemeMode.system;
  StudyOrderMode _studyOrderMode = StudyOrderMode.important;
  StudyQuizMode _studyQuizMode = StudyQuizMode.quiz;

  int _bookTotalWords = 0;
  int _bookLearnedWords = 0;
  int _dueReviewCount = 0;
  int _todayStudied = 0;
  int _todayReviewed = 0;
  bool _todayCheckedIn = false;
  int _streakDays = 0;
  int _totalCheckinDays = 0;

  Set<int> _favoriteIds = {};
  List<WordEntry> _favoriteWords = [];
  Map<String, DailyRecord> _recordsByDate = {};

  bool get initialized => _initialized;
  bool get loading => _loading;
  String get initHint => _initHint;

  String get currentBookId => _currentBookId;
  WordBookMeta get currentBook => SeedLoader.books.firstWhere(
        (b) => b.id == _currentBookId,
        orElse: () => SeedLoader.books.first,
      );
  List<WordBookMeta> get allBooks => SeedLoader.books;

  int get dailyGoal => _dailyGoal;
  ThemeMode get themeMode => _themeMode;
  StudyOrderMode get studyOrderMode => _studyOrderMode;
  StudyQuizMode get studyQuizMode => _studyQuizMode;
  bool get prioritizeImportant => _studyOrderMode == StudyOrderMode.important;

  int get bookTotalWords => _bookTotalWords;
  int get bookLearnedWords => _bookLearnedWords;
  int get dueReviewCount => _dueReviewCount;
  int get todayStudied => _todayStudied;
  int get todayReviewed => _todayReviewed;
  bool get todayCheckedIn => _todayCheckedIn;
  int get streakDays => _streakDays;
  int get totalCheckinDays => _totalCheckinDays;

  int get remainingNewGoal =>
      (_dailyGoal - _todayStudied).clamp(0, _dailyGoal);
  double get todayGoalProgress =>
      _dailyGoal == 0 ? 0 : (_todayStudied / _dailyGoal).clamp(0.0, 1.0);
  double get bookProgress =>
      _bookTotalWords == 0 ? 0 : (_bookLearnedWords / _bookTotalWords).clamp(0.0, 1.0);

  List<WordEntry> get favoriteWords => _favoriteWords;
  Map<String, DailyRecord> get recordsByDate => _recordsByDate;

  bool isFavorite(int wordId) => _favoriteIds.contains(wordId);

  Future<void> init() async {
    if (_initialized) return;
    _loading = true;
    notifyListeners();

    _prefs = await SharedPreferences.getInstance();
    _currentBookId = _prefs?.getString('current_book_id') ?? 'cet4';
    _dailyGoal = _prefs?.getInt('daily_goal') ?? 20;
    final orderIdx = _prefs?.getInt('study_order_mode') ?? 0;
    _studyOrderMode =
        StudyOrderMode.values[orderIdx.clamp(0, StudyOrderMode.values.length - 1)];
    final quizIdx = _prefs?.getInt('study_quiz_mode') ?? 0;
    _studyQuizMode =
        StudyQuizMode.values[quizIdx.clamp(0, StudyQuizMode.values.length - 1)];
    final themeIndex = _prefs?.getInt('theme_mode') ?? 0;
    _themeMode = ThemeMode.values[themeIndex.clamp(0, ThemeMode.values.length - 1)];

    final dbPath = p.join(await getDatabasesPath(), 'word_checkin_v2.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE words (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            book_id TEXT NOT NULL,
            word TEXT NOT NULL,
            phonetic TEXT,
            meaning TEXT,
            example TEXT,
            example_cn TEXT
          )
        ''');
        await db.execute('CREATE INDEX idx_words_book ON words(book_id)');
        await db.execute('CREATE INDEX idx_words_word ON words(word)');

        await db.execute('''
          CREATE TABLE word_progress (
            word_id INTEGER PRIMARY KEY,
            stage INTEGER NOT NULL DEFAULT 0,
            next_review_date TEXT NOT NULL,
            last_studied_date TEXT NOT NULL,
            review_count INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_progress_due ON word_progress(next_review_date)',
        );

        await db.execute('''
          CREATE TABLE favorites (
            word_id INTEGER PRIMARY KEY,
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE daily_records (
            date_key TEXT PRIMARY KEY,
            studied_count INTEGER NOT NULL DEFAULT 0,
            reviewed_count INTEGER NOT NULL DEFAULT 0,
            checked_in INTEGER NOT NULL DEFAULT 0,
            note TEXT NOT NULL DEFAULT ''
          )
        ''');
      },
    );

    await _seedIfNeeded();
    await refreshDashboard();

    _initialized = true;
    _loading = false;
    notifyListeners();
  }

  static const int _currentDictVersion = 2;

  Future<void> _seedIfNeeded() async {
    final db = _db!;
    final countResult = await db.rawQuery('SELECT COUNT(*) AS c FROM words');
    final existing = Sqflite.firstIntValue(countResult) ?? 0;
    final savedDictVer = _prefs?.getInt('dict_version') ?? 1;

    if (existing > 0 && savedDictVer >= _currentDictVersion) return;

    // Lossless migration: snapshot learned progress & favorites by (book_id, lower(word))
    final savedProgress = <String, Map<String, Object?>>{};
    final savedFavs = <String, int>{};
    if (existing > 0) {
      _initHint = '正在无损升级精炼词库（含全新六级）…';
      notifyListeners();

      final progRows = await db.rawQuery('''
        SELECT w.book_id, LOWER(w.word) AS lw, wp.stage, wp.next_review_date,
               wp.last_studied_date, wp.review_count
        FROM word_progress wp
        INNER JOIN words w ON w.id = wp.word_id
      ''');
      for (final r in progRows) {
        savedProgress['${r['book_id']}|${r['lw']}'] = r;
      }

      final favRows = await db.rawQuery('''
        SELECT w.book_id, LOWER(w.word) AS lw, f.created_at
        FROM favorites f
        INNER JOIN words w ON w.id = f.word_id
      ''');
      for (final r in favRows) {
        savedFavs['${r['book_id']}|${r['lw']}'] = (r['created_at'] as int?) ?? 0;
      }

      await db.transaction((txn) async {
        await txn.delete('word_progress');
        await txn.delete('favorites');
        await txn.delete('words');
      });
    }

    for (final book in SeedLoader.books) {
      _initHint = '正在导入「${book.name}」…';
      notifyListeners();

      final list = await SeedLoader.loadBookWords(book);
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final item in list) {
          batch.insert('words', {
            'book_id': book.id,
            'word': (item['word'] as String? ?? '').trim(),
            'phonetic': (item['phonetic'] as String? ?? '').trim(),
            'meaning': (item['meaning'] as String? ?? '').trim(),
            'example': (item['example'] as String? ?? '').trim(),
            'example_cn': (item['exampleCn'] as String? ?? '').trim(),
          });
        }
        await batch.commit(noResult: true);
      });
    }

    // Restore migrated progress & favorites onto new word IDs
    if (savedProgress.isNotEmpty || savedFavs.isNotEmpty) {
      final allNewWords = await db.rawQuery(
        'SELECT id, book_id, LOWER(word) AS lw FROM words',
      );
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final w in allNewWords) {
          final key = '${w['book_id']}|${w['lw']}';
          final newId = w['id'] as int;
          final p = savedProgress[key];
          if (p != null) {
            batch.insert(
              'word_progress',
              {
                'word_id': newId,
                'stage': p['stage'],
                'next_review_date': p['next_review_date'],
                'last_studied_date': p['last_studied_date'],
                'review_count': p['review_count'],
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          final f = savedFavs[key];
          if (f != null) {
            batch.insert(
              'favorites',
              {'word_id': newId, 'created_at': f},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        await batch.commit(noResult: true);
      });
    }

    await _prefs?.setInt('dict_version', _currentDictVersion);
    // Compact SQLite file size after bulk dictionary seed/migration
    await db.execute('VACUUM');
  }

  Future<void> refreshDashboard() async {
    final db = _db;
    if (db == null) return;
    final todayKey = formatDateKey(DateTime.now());

    final totalRes = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM words WHERE book_id = ?',
      [_currentBookId],
    );
    _bookTotalWords = Sqflite.firstIntValue(totalRes) ?? 0;

    final learnedRes = await db.rawQuery(
      '''
      SELECT COUNT(*) AS c FROM word_progress wp
      INNER JOIN words w ON w.id = wp.word_id
      WHERE w.book_id = ?
      ''',
      [_currentBookId],
    );
    _bookLearnedWords = Sqflite.firstIntValue(learnedRes) ?? 0;

    final dueRes = await db.rawQuery(
      '''
      SELECT COUNT(*) AS c FROM word_progress wp
      INNER JOIN words w ON w.id = wp.word_id
      WHERE w.book_id = ? AND wp.next_review_date <= ?
      ''',
      [_currentBookId, todayKey],
    );
    _dueReviewCount = Sqflite.firstIntValue(dueRes) ?? 0;

    // Daily records
    final recRows = await db.query('daily_records');
    _recordsByDate = {
      for (final row in recRows)
        row['date_key'] as String: DailyRecord.fromMap(row),
    };
    final todayRec = _recordsByDate[todayKey];
    _todayStudied = todayRec?.studiedCount ?? 0;
    _todayReviewed = todayRec?.reviewedCount ?? 0;
    _todayCheckedIn = todayRec?.checkedIn ?? false;

    _totalCheckinDays =
        _recordsByDate.values.where((r) => r.checkedIn).length;
    _streakDays = _calculateStreak(todayKey);

    // Favorites
    final favRows = await db.rawQuery('''
      SELECT w.* FROM words w
      INNER JOIN favorites f ON f.word_id = w.id
      ORDER BY f.created_at DESC
    ''');
    _favoriteWords = favRows.map(WordEntry.fromMap).toList();
    _favoriteIds = _favoriteWords.map((w) => w.id).toSet();

    notifyListeners();
  }

  int _calculateStreak(String todayKey) {
    int streak = 0;
    var cursor = parseDateKey(todayKey);
    // If not checked in today yet, allow counting streak up to yesterday
    if (!(_recordsByDate[todayKey]?.checkedIn ?? false)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (true) {
      final key = formatDateKey(cursor);
      if (_recordsByDate[key]?.checkedIn ?? false) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  Future<void> setCurrentBook(String bookId) async {
    if (_currentBookId == bookId) return;
    _currentBookId = bookId;
    await _prefs?.setString('current_book_id', bookId);
    await refreshDashboard();
  }

  Future<void> setDailyGoal(int goal) async {
    _dailyGoal = goal.clamp(5, 200);
    await _prefs?.setInt('daily_goal', _dailyGoal);
    await _maybeAutoCheckinToday();
    await refreshDashboard();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _prefs?.setInt('theme_mode', mode.index);
    notifyListeners();
  }

  Future<void> cycleThemeMode() async {
    final next = switch (_themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await setThemeMode(next);
  }

  Future<void> setStudyQuizMode(StudyQuizMode mode) async {
    _studyQuizMode = mode;
    await _prefs?.setInt('study_quiz_mode', mode.index);
    notifyListeners();
  }

  /// Fetch [count] words from current book for the home Word Constellation visual.
  Future<List<WordEntry>> fetchConstellationWords({int count = 8}) async {
    final db = _db;
    if (db == null) return [];
    final rows = await db.rawQuery(
      '''
      SELECT * FROM words
      WHERE book_id = ? AND LENGTH(word) BETWEEN 4 AND 12
      ORDER BY RANDOM()
      LIMIT ?
      ''',
      [_currentBookId, count],
    );
    return rows.map(WordEntry.fromMap).toList();
  }

  /// Fetch [count] random distractor meanings from the same book for 4-choice quiz.
  Future<List<String>> fetchDistractorMeanings({
    required int excludeWordId,
    required String bookId,
    required String correctMeaning,
    int count = 3,
  }) async {
    final db = _db!;
    final rows = await db.rawQuery(
      '''
      SELECT meaning FROM words
      WHERE book_id = ? AND id != ? AND meaning != ''
      ORDER BY RANDOM()
      LIMIT ?
      ''',
      [bookId, excludeWordId, count + 6],
    );
    final result = <String>[];
    final seen = <String>{correctMeaning.trim()};
    for (final r in rows) {
      final m = ((r['meaning'] as String?) ?? '').trim();
      if (m.isNotEmpty && !seen.contains(m)) {
        seen.add(m);
        result.add(m);
        if (result.length == count) break;
      }
    }
    return result;
  }

  Future<void> setStudyOrderMode(StudyOrderMode mode) async {
    _studyOrderMode = mode;
    await _prefs?.setInt('study_order_mode', mode.index);
    notifyListeners();
  }

  Future<StudyOrderMode> cycleStudyOrderMode() async {
    final next = switch (_studyOrderMode) {
      StudyOrderMode.important => StudyOrderMode.random,
      StudyOrderMode.random => StudyOrderMode.sequential,
      StudyOrderMode.sequential => StudyOrderMode.important,
    };
    await setStudyOrderMode(next);
    return next;
  }

  /// Fetch unlearned words for a new study session according to [studyOrderMode]:
  /// - important: core exam words surfaced first
  /// - random: true random shuffle across all unlearned words in the book
  /// - sequential: alphabetical A-Z order
  Future<List<WordEntry>> fetchNewWordsForSession({int? limit}) async {
    final db = _db!;
    final targetCount =
        limit ?? (remainingNewGoal > 0 ? remainingNewGoal : _dailyGoal);

    if (_studyOrderMode == StudyOrderMode.random) {
      final rows = await db.rawQuery(
        '''
        SELECT w.* FROM words w
        LEFT JOIN word_progress wp ON wp.word_id = w.id
        WHERE w.book_id = ? AND wp.word_id IS NULL
        ORDER BY RANDOM()
        LIMIT ?
        ''',
        [_currentBookId, targetCount],
      );
      return rows.map(WordEntry.fromMap).toList();
    }

    final poolLimit =
        _studyOrderMode == StudyOrderMode.important ? targetCount * 5 : targetCount;
    final rows = await db.rawQuery(
      '''
      SELECT w.* FROM words w
      LEFT JOIN word_progress wp ON wp.word_id = w.id
      WHERE w.book_id = ? AND wp.word_id IS NULL
      ORDER BY w.id ASC
      LIMIT ?
      ''',
      [_currentBookId, poolLimit],
    );
    final words = rows.map(WordEntry.fromMap).toList();
    if (_studyOrderMode == StudyOrderMode.important && words.length > targetCount) {
      words.sort((a, b) {
        final cmp = b.importanceLevel.compareTo(a.importanceLevel);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
      return words.take(targetCount).toList();
    }
    return words;
  }

  /// Fetch due words for a review session.
  Future<List<WordEntry>> fetchDueReviewWords({int limit = 40}) async {
    final db = _db!;
    final todayKey = formatDateKey(DateTime.now());
    final rows = await db.rawQuery(
      '''
      SELECT w.* FROM words w
      INNER JOIN word_progress wp ON wp.word_id = w.id
      WHERE w.book_id = ? AND wp.next_review_date <= ?
      ORDER BY wp.next_review_date ASC, wp.stage ASC
      LIMIT ?
      ''',
      [_currentBookId, todayKey, limit],
    );
    return rows.map(WordEntry.fromMap).toList();
  }

  /// Record recall outcome using spaced repetition curve.
  Future<bool> recordWordResult({
    required int wordId,
    required RecallRating rating,
    required bool isReview,
  }) async {
    final db = _db!;
    final now = DateTime.now();
    final todayKey = formatDateKey(now);

    final existingRows = await db.query(
      'word_progress',
      where: 'word_id = ?',
      whereArgs: [wordId],
    );

    int nextStage = 0;
    int reviewCount = 1;
    if (existingRows.isNotEmpty) {
      final prev = WordProgress.fromMap(existingRows.first);
      reviewCount = prev.reviewCount + 1;
      switch (rating) {
        case RecallRating.know:
          nextStage = (prev.stage + 1).clamp(0, _reviewIntervals.length - 1);
        case RecallRating.vague:
          nextStage = 0;
        case RecallRating.forget:
          nextStage = 0;
      }
    } else {
      nextStage = rating == RecallRating.know ? 1 : 0;
    }

    final intervalDays = switch (rating) {
      RecallRating.know => _reviewIntervals[nextStage],
      RecallRating.vague => 1,
      RecallRating.forget => 1,
    };
    final nextDate = formatDateKey(now.add(Duration(days: intervalDays)));

    await db.insert(
      'word_progress',
      {
        'word_id': wordId,
        'stage': nextStage,
        'next_review_date': nextDate,
        'last_studied_date': todayKey,
        'review_count': reviewCount,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    // Update today's record
    final currentRec = _recordsByDate[todayKey];
    final newStudied = (currentRec?.studiedCount ?? 0) + (isReview ? 0 : 1);
    final newReviewed = (currentRec?.reviewedCount ?? 0) + (isReview ? 1 : 0);
    final wasCheckedIn = currentRec?.checkedIn ?? false;
    final shouldCheckIn = wasCheckedIn || newStudied >= _dailyGoal;

    await db.insert(
      'daily_records',
      {
        'date_key': todayKey,
        'studied_count': newStudied,
        'reviewed_count': newReviewed,
        'checked_in': shouldCheckIn ? 1 : 0,
        'note': currentRec?.note ?? '',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await refreshDashboard();
    return !wasCheckedIn && shouldCheckIn;
  }

  Future<void> _maybeAutoCheckinToday() async {
    final db = _db;
    if (db == null) return;
    final todayKey = formatDateKey(DateTime.now());
    final rec = _recordsByDate[todayKey];
    if (rec != null && !rec.checkedIn && rec.studiedCount >= _dailyGoal) {
      await db.update(
        'daily_records',
        {'checked_in': 1},
        where: 'date_key = ?',
        whereArgs: [todayKey],
      );
    }
  }

  Future<void> saveDailyRecord({
    required String dateKey,
    required int studiedCount,
    required int reviewedCount,
    required bool checkedIn,
    required String note,
  }) async {
    final db = _db!;
    await db.insert(
      'daily_records',
      {
        'date_key': dateKey,
        'studied_count': studiedCount.clamp(0, 999),
        'reviewed_count': reviewedCount.clamp(0, 999),
        'checked_in': checkedIn ? 1 : 0,
        'note': note.trim(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await refreshDashboard();
  }

  Future<void> toggleFavorite(int wordId) async {
    final db = _db!;
    if (_favoriteIds.contains(wordId)) {
      await db.delete('favorites', where: 'word_id = ?', whereArgs: [wordId]);
    } else {
      await db.insert(
        'favorites',
        {
          'word_id': wordId,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await refreshDashboard();
  }

  Future<List<WordEntry>> searchWords(String query, {bool currentBookOnly = false}) async {
    final db = _db!;
    final q = query.trim();
    if (q.isEmpty) return [];
    final like = '%$q%';
    final rows = currentBookOnly
        ? await db.query(
            'words',
            where: 'book_id = ? AND (word LIKE ? OR meaning LIKE ?)',
            whereArgs: [_currentBookId, like, like],
            orderBy: 'CASE WHEN LOWER(word) = LOWER(?) THEN 0 ELSE 1 END, LENGTH(word) ASC',
            limit: 60,
          )
        : await db.rawQuery(
            '''
            SELECT * FROM words
            WHERE word LIKE ? OR meaning LIKE ?
            ORDER BY CASE WHEN LOWER(word) = LOWER(?) THEN 0 ELSE 1 END, LENGTH(word) ASC
            LIMIT 60
            ''',
            [like, like, q],
          );
    return rows.map(WordEntry.fromMap).toList();
  }

  Future<Map<String, (int learned, int total)>> getAllBookStats() async {
    final db = _db!;
    final result = <String, (int, int)>{};
    for (final book in SeedLoader.books) {
      final t = Sqflite.firstIntValue(
            await db.rawQuery(
              'SELECT COUNT(*) FROM words WHERE book_id = ?',
              [book.id],
            ),
          ) ??
          0;
      final l = Sqflite.firstIntValue(
            await db.rawQuery(
              '''
              SELECT COUNT(*) FROM word_progress wp
              INNER JOIN words w ON w.id = wp.word_id
              WHERE w.book_id = ?
              ''',
              [book.id],
            ),
          ) ??
          0;
      result[book.id] = (l, t);
    }
    return result;
  }

  // =========================================================================
  // Hidden Hacker / God-Mode Console Override APIs
  // =========================================================================

  Future<Map<String, int>> getDbTableCounts() async {
    final db = _db!;
    Future<int> countOf(String table) async {
      final res = await db.rawQuery('SELECT COUNT(*) FROM $table');
      return Sqflite.firstIntValue(res) ?? 0;
    }

    return {
      'words': await countOf('words'),
      'word_progress': await countOf('word_progress'),
      'daily_records': await countOf('daily_records'),
      'favorites': await countOf('favorites'),
    };
  }

  /// Directly overwrite today's studied/reviewed count, goal, check-in state, and note.
  Future<void> hackSetTodayStats({
    required int studied,
    required int reviewed,
    required int dailyGoal,
    required bool checkedIn,
    String? note,
  }) async {
    final db = _db!;
    final todayKey = formatDateKey(DateTime.now());
    _dailyGoal = dailyGoal.clamp(1, 500);
    await _prefs?.setInt('daily_goal', _dailyGoal);

    final existingNote = note ?? (_recordsByDate[todayKey]?.note ?? '');
    await db.insert(
      'daily_records',
      {
        'date_key': todayKey,
        'studied_count': studied.clamp(0, 9999),
        'reviewed_count': reviewed.clamp(0, 9999),
        'checked_in': checkedIn ? 1 : 0,
        'note': existingNote.trim(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await refreshDashboard();
  }

  /// Delete a specific daily record by YYYY-MM-DD key.
  Future<void> hackDeleteDailyRecord(String dateKey) async {
    final db = _db!;
    await db.delete(
      'daily_records',
      where: 'date_key = ?',
      whereArgs: [dateKey],
    );
    await refreshDashboard();
  }

  /// Clear all check-in records only (keep learned words & favorites).
  Future<void> hackClearAllCheckinRecords() async {
    final db = _db!;
    await db.delete('daily_records');
    await refreshDashboard();
  }

  /// Clear learned progress of current book only.
  Future<int> hackResetCurrentBookProgress() async {
    final db = _db!;
    final deleted = await db.rawDelete(
      '''
      DELETE FROM word_progress
      WHERE word_id IN (SELECT id FROM words WHERE book_id = ?)
      ''',
      [_currentBookId],
    );
    await refreshDashboard();
    return deleted;
  }

  /// Batch update memory-curve stage for all learned words in current book.
  Future<int> hackSetCurrentBookStage(int stage, {int daysOffset = 7}) async {
    final db = _db!;
    final targetStage = stage.clamp(0, _reviewIntervals.length - 1);
    final nextDate = formatDateKey(DateTime.now().add(Duration(days: daysOffset)));
    final changed = await db.rawUpdate(
      '''
      UPDATE word_progress
      SET stage = ?, next_review_date = ?
      WHERE word_id IN (SELECT id FROM words WHERE book_id = ?)
      ''',
      [targetStage, nextDate, _currentBookId],
    );
    await refreshDashboard();
    return changed;
  }

  /// Find a word by exact spelling (case-insensitive) across all books or current book.
  Future<WordEntry?> hackFindExactWord(String word) async {
    final db = _db!;
    final rows = await db.rawQuery(
      'SELECT * FROM words WHERE LOWER(word) = LOWER(?) LIMIT 1',
      [word.trim()],
    );
    if (rows.isEmpty) return null;
    return WordEntry.fromMap(rows.first);
  }

  /// Set a single word's learning state: 'mastered', 'due', or 'unlearned'.
  Future<bool> hackSetSingleWordState(String word, String mode) async {
    final entry = await hackFindExactWord(word);
    if (entry == null) return false;
    final db = _db!;
    final now = DateTime.now();
    final todayKey = formatDateKey(now);

    if (mode == 'unlearned') {
      await db.delete(
        'word_progress',
        where: 'word_id = ?',
        whereArgs: [entry.id],
      );
    } else if (mode == 'due') {
      await db.insert(
        'word_progress',
        {
          'word_id': entry.id,
          'stage': 0,
          'next_review_date': todayKey,
          'last_studied_date': todayKey,
          'review_count': 1,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.insert(
        'word_progress',
        {
          'word_id': entry.id,
          'stage': _reviewIntervals.length - 1,
          'next_review_date': formatDateKey(now.add(const Duration(days: 30))),
          'last_studied_date': todayKey,
          'review_count': 6,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await refreshDashboard();
    return true;
  }

  /// Insert a custom word into the current book.
  Future<void> hackInsertCustomWord({
    required String word,
    required String phonetic,
    required String meaning,
    required String example,
    required String exampleCn,
  }) async {
    final db = _db!;
    await db.insert('words', {
      'book_id': _currentBookId,
      'word': word.trim(),
      'phonetic': phonetic.trim(),
      'meaning': meaning.trim(),
      'example': example.trim(),
      'example_cn': exampleCn.trim(),
    });
    await refreshDashboard();
  }

  /// Inject a continuous N-day check-in streak ending today.
  Future<void> hackInjectStreak(int days) async {
    final db = _db!;
    final safeDays = days.clamp(1, 3650);
    final now = DateTime.now();

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (int i = 0; i < safeDays; i++) {
        final dt = now.subtract(Duration(days: i));
        final key = formatDateKey(dt);
        final existing = _recordsByDate[key];
        final studied = (existing?.studiedCount ?? 0) > 0
            ? existing!.studiedCount
            : (_dailyGoal + (i % 7) * 3);
        final reviewed = (existing?.reviewedCount ?? 0) > 0
            ? existing!.reviewedCount
            : (10 + (i % 5) * 4);
        batch.insert(
          'daily_records',
          {
            'date_key': key,
            'studied_count': studied,
            'reviewed_count': reviewed,
            'checked_in': 1,
            'note': existing?.note.isNotEmpty == true
                ? existing!.note
                : 'SYS_OVERRIDE',
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    await refreshDashboard();
  }

  /// Mark N unlearned words (or all if count < 0) in the current book as learned.
  Future<int> hackBoostBookProgress(int count) async {
    final db = _db!;
    final now = DateTime.now();
    final todayKey = formatDateKey(now);
    final nextDate = formatDateKey(now.add(const Duration(days: 7)));

    final rows = count < 0
        ? await db.rawQuery(
            '''
            SELECT w.id FROM words w
            LEFT JOIN word_progress wp ON wp.word_id = w.id
            WHERE w.book_id = ? AND wp.word_id IS NULL
            ORDER BY w.id ASC
            ''',
            [_currentBookId],
          )
        : await db.rawQuery(
            '''
            SELECT w.id FROM words w
            LEFT JOIN word_progress wp ON wp.word_id = w.id
            WHERE w.book_id = ? AND wp.word_id IS NULL
            ORDER BY w.id ASC
            LIMIT ?
            ''',
            [_currentBookId, count],
          );

    if (rows.isEmpty) return 0;

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          'word_progress',
          {
            'word_id': row['id'] as int,
            'stage': 3,
            'next_review_date': nextDate,
            'last_studied_date': todayKey,
            'review_count': 3,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    await refreshDashboard();
    return rows.length;
  }

  /// Force up to [limit] learned words in current book to be due for review today.
  Future<int> hackForceDueReviews({int limit = 30}) async {
    final db = _db!;
    final todayKey = formatDateKey(DateTime.now());
    final rows = await db.rawQuery(
      '''
      SELECT wp.word_id FROM word_progress wp
      INNER JOIN words w ON w.id = wp.word_id
      WHERE w.book_id = ?
      ORDER BY wp.word_id ASC
      LIMIT ?
      ''',
      [_currentBookId, limit],
    );
    if (rows.isEmpty) return 0;

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.update(
          'word_progress',
          {'next_review_date': todayKey},
          where: 'word_id = ?',
          whereArgs: [row['word_id']],
        );
      }
      await batch.commit(noResult: true);
    });
    await refreshDashboard();
    return rows.length;
  }

  /// Postpone all due reviews in current book by 30 days.
  Future<int> hackClearDueReviews() async {
    final db = _db!;
    final now = DateTime.now();
    final todayKey = formatDateKey(now);
    final futureKey = formatDateKey(now.add(const Duration(days: 30)));
    final changed = await db.rawUpdate(
      '''
      UPDATE word_progress
      SET next_review_date = ?
      WHERE next_review_date <= ?
        AND word_id IN (SELECT id FROM words WHERE book_id = ?)
      ''',
      [futureKey, todayKey, _currentBookId],
    );
    await refreshDashboard();
    return changed;
  }

  /// Randomly favorite [count] words from the current book.
  Future<int> hackSeedRandomFavorites(int count) async {
    final db = _db!;
    final rows = await db.rawQuery(
      '''
      SELECT w.id FROM words w
      LEFT JOIN favorites f ON f.word_id = w.id
      WHERE w.book_id = ? AND f.word_id IS NULL
      ORDER BY RANDOM()
      LIMIT ?
      ''',
      [_currentBookId, count],
    );
    if (rows.isEmpty) return 0;
    final ts = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          'favorites',
          {'word_id': row['id'] as int, 'created_at': ts},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    await refreshDashboard();
    return rows.length;
  }

  /// Clear all favorites.
  Future<void> hackClearFavorites() async {
    final db = _db!;
    await db.delete('favorites');
    await refreshDashboard();
  }

  /// Wipe all learning progress, check-in records, and favorites (keeps dictionaries).
  Future<void> hackResetAllUserData() async {
    final db = _db!;
    await db.transaction((txn) async {
      await txn.delete('word_progress');
      await txn.delete('daily_records');
      await txn.delete('favorites');
    });
    await refreshDashboard();
  }

  // =========================================================================
  // Consistent / Non-Contradictory Sync Engine for Hacker Console v2.3
  // =========================================================================

  /// Internal helper: adjust current book's learned word count by [delta] (+/-).
  Future<int> _adjustCurrentBookWordsBy(int delta, {String? dateKey}) async {
    final db = _db!;
    if (delta == 0) return 0;
    final now = DateTime.now();
    final studiedDay = dateKey ?? formatDateKey(now);
    final nextReview = formatDateKey(now.add(const Duration(days: 7)));

    if (delta > 0) {
      final rows = await db.rawQuery(
        '''
        SELECT w.id FROM words w
        LEFT JOIN word_progress wp ON wp.word_id = w.id
        WHERE w.book_id = ? AND wp.word_id IS NULL
        ORDER BY w.id ASC
        LIMIT ?
        ''',
        [_currentBookId, delta],
      );
      if (rows.isEmpty) return 0;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final row in rows) {
          batch.insert(
            'word_progress',
            {
              'word_id': row['id'] as int,
              'stage': 2,
              'next_review_date': nextReview,
              'last_studied_date': studiedDay,
              'review_count': 2,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
      return rows.length;
    } else {
      final removeCount = -delta;
      final rows = await db.rawQuery(
        '''
        SELECT wp.word_id FROM word_progress wp
        INNER JOIN words w ON w.id = wp.word_id
        WHERE w.book_id = ?
        ORDER BY wp.last_studied_date DESC, wp.word_id DESC
        LIMIT ?
        ''',
        [_currentBookId, removeCount],
      );
      if (rows.isEmpty) return 0;
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final row in rows) {
          batch.delete(
            'word_progress',
            where: 'word_id = ?',
            whereArgs: [row['word_id']],
          );
        }
        await batch.commit(noResult: true);
      });
      return -rows.length;
    }
  }

  /// Set exact continuous streak days ending today, and auto-sync learned words
  /// so check-in history and total learned words never contradict each other.
  Future<({int streakDays, int wordsSynced})> hackSetConsistentStreak(
    int targetDays,
  ) async {
    final db = _db!;
    final safeDays = targetDays.clamp(0, 3650);
    final now = DateTime.now();
    int addedStudiedTotal = 0;

    await db.transaction((txn) async {
      final batch = txn.batch();
      if (safeDays == 0) {
        // Break streak at today and yesterday
        for (int i = 0; i < 2; i++) {
          final k = formatDateKey(now.subtract(Duration(days: i)));
          final ex = _recordsByDate[k];
          if (ex != null && ex.checkedIn) {
            batch.update(
              'daily_records',
              {'checked_in': 0},
              where: 'date_key = ?',
              whereArgs: [k],
            );
          }
        }
      } else {
        for (int i = 0; i < safeDays; i++) {
          final dt = now.subtract(Duration(days: i));
          final key = formatDateKey(dt);
          final ex = _recordsByDate[key];
          final prevStudied = ex?.studiedCount ?? 0;
          final targetStudied =
              prevStudied >= _dailyGoal ? prevStudied : _dailyGoal;
          if (targetStudied > prevStudied) {
            addedStudiedTotal += (targetStudied - prevStudied);
          }
          final targetReviewed =
              (ex?.reviewedCount ?? 0) > 0 ? ex!.reviewedCount : (_dailyGoal ~/ 2);
          batch.insert(
            'daily_records',
            {
              'date_key': key,
              'studied_count': targetStudied,
              'reviewed_count': targetReviewed,
              'checked_in': 1,
              'note': ex?.note.isNotEmpty == true ? ex!.note : '坚持打卡',
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        // Explicitly break the day right before targetDays so streak equals targetDays exactly
        final breakKey = formatDateKey(now.subtract(Duration(days: safeDays)));
        if (_recordsByDate[breakKey]?.checkedIn ?? false) {
          batch.update(
            'daily_records',
            {'checked_in': 0},
            where: 'date_key = ?',
            whereArgs: [breakKey],
          );
        }
      }
      await batch.commit(noResult: true);
    });

    int wordsSynced = 0;
    if (addedStudiedTotal > 0) {
      wordsSynced = await _adjustCurrentBookWordsBy(addedStudiedTotal);
    }
    await refreshDashboard();
    return (streakDays: _streakDays, wordsSynced: wordsSynced);
  }

  /// Set exact learned word count for current book, and auto-sync today's record
  /// so total learned words and daily studied count remain consistent.
  Future<({int learnedNow, int delta})> hackSetConsistentLearnedCount(
    int targetCount,
  ) async {
    final safeTarget = targetCount.clamp(0, _bookTotalWords);
    final delta = safeTarget - _bookLearnedWords;
    if (delta == 0) return (learnedNow: _bookLearnedWords, delta: 0);

    final actualDelta = await _adjustCurrentBookWordsBy(delta);
    final db = _db!;
    final todayKey = formatDateKey(DateTime.now());
    final todayRec = _recordsByDate[todayKey];
    final newTodayStudied = ((todayRec?.studiedCount ?? 0) + actualDelta)
        .clamp(0, safeTarget);
    final newCheckedIn =
        (todayRec?.checkedIn ?? false) && safeTarget > 0 ||
            newTodayStudied >= _dailyGoal;

    await db.insert(
      'daily_records',
      {
        'date_key': todayKey,
        'studied_count': newTodayStudied,
        'reviewed_count': todayRec?.reviewedCount ?? 0,
        'checked_in': newCheckedIn ? 1 : 0,
        'note': todayRec?.note ?? '',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await refreshDashboard();
    return (learnedNow: _bookLearnedWords, delta: actualDelta);
  }

  /// Set or cancel check-in for any chosen date, automatically syncing learned word
  /// count and recomputing continuous streak days with zero contradictions.
  Future<({int wordsDelta, int streakDays})> hackSetConsistentDateCheckin({
    required String dateKey,
    required bool checkedIn,
    required int studiedCount,
    required int reviewedCount,
    required String note,
  }) async {
    final db = _db!;
    final prev = _recordsByDate[dateKey];
    final prevStudied = prev?.studiedCount ?? 0;

    final effectiveStudied = checkedIn
        ? (studiedCount >= _dailyGoal ? studiedCount : _dailyGoal)
        : 0;
    final effectiveReviewed = checkedIn ? reviewedCount.clamp(0, 999) : 0;

    await db.insert(
      'daily_records',
      {
        'date_key': dateKey,
        'studied_count': effectiveStudied,
        'reviewed_count': effectiveReviewed,
        'checked_in': checkedIn ? 1 : 0,
        'note': checkedIn ? note.trim() : '',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    final wordDeltaNeeded = effectiveStudied - prevStudied;
    int actualWordDelta = 0;
    if (wordDeltaNeeded != 0) {
      actualWordDelta = await _adjustCurrentBookWordsBy(
        wordDeltaNeeded,
        dateKey: dateKey,
      );
    }
    await refreshDashboard();
    return (wordsDelta: actualWordDelta, streakDays: _streakDays);
  }

  /// Set exact total check-in days across history while keeping
  /// streakDays <= totalCheckinDays and syncing learned word count consistently.
  Future<({int totalDays, int streakDays, int wordsDelta})>
      hackSetConsistentTotalCheckins(int targetTotal) async {
    final db = _db!;
    final safeTarget = targetTotal.clamp(0, 3650);
    final currentTotal = _totalCheckinDays;
    final diff = safeTarget - currentTotal;
    if (diff == 0) {
      return (
        totalDays: _totalCheckinDays,
        streakDays: _streakDays,
        wordsDelta: 0,
      );
    }

    int wordDeltaNeeded = 0;
    if (diff > 0) {
      // Pick [diff] unchecked dates before the current streak gap so we don't accidentally alter streakDays
      final now = DateTime.now();
      var cursor = now.subtract(Duration(days: _streakDays + 2));
      int added = 0;
      await db.transaction((txn) async {
        final batch = txn.batch();
        while (added < diff) {
          final key = formatDateKey(cursor);
          final ex = _recordsByDate[key];
          if (!(ex?.checkedIn ?? false)) {
            final prevStudied = ex?.studiedCount ?? 0;
            final targetStudied =
                prevStudied >= _dailyGoal ? prevStudied : _dailyGoal;
            wordDeltaNeeded += (targetStudied - prevStudied);
            batch.insert(
              'daily_records',
              {
                'date_key': key,
                'studied_count': targetStudied,
                'reviewed_count':
                    (ex?.reviewedCount ?? 0) > 0 ? ex!.reviewedCount : (_dailyGoal ~/ 2),
                'checked_in': 1,
                'note': ex?.note.isNotEmpty == true ? ex!.note : '历史补录',
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            added++;
          }
          cursor = cursor.subtract(const Duration(days: 1));
        }
        await batch.commit(noResult: true);
      });
    } else {
      // Remove [drop] oldest checked-in days first
      final drop = -diff;
      final checkedRows = await db.query(
        'daily_records',
        where: 'checked_in = 1',
        orderBy: 'date_key ASC',
        limit: drop,
      );
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final row in checkedRows) {
          final rec = DailyRecord.fromMap(row);
          wordDeltaNeeded -= rec.studiedCount;
          batch.update(
            'daily_records',
            {'checked_in': 0, 'studied_count': 0, 'reviewed_count': 0},
            where: 'date_key = ?',
            whereArgs: [rec.dateKey],
          );
        }
        await batch.commit(noResult: true);
      });
    }

    int actualWordsDelta = 0;
    if (wordDeltaNeeded != 0) {
      actualWordsDelta = await _adjustCurrentBookWordsBy(wordDeltaNeeded);
    }
    await refreshDashboard();
    return (
      totalDays: _totalCheckinDays,
      streakDays: _streakDays,
      wordsDelta: actualWordsDelta,
    );
  }
}
