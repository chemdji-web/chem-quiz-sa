import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

class ImportResult {
  final int addedQuestions;
  final int addedTopics;
  final List<String> errors;

  const ImportResult({
    required this.addedQuestions,
    required this.addedTopics,
    this.errors = const [],
  });
}

class QuestionRepository extends ChangeNotifier {
  static const _customTopicsKey = 'chem_custom_topics_v1';
  static const _customQuestionsKey = 'chem_custom_questions_v1';
  static const _editedBuiltInKey = 'chem_edited_builtin_v1';
  static const _deletedBuiltInIdsKey = 'chem_deleted_builtin_ids_v1';
  static const _soloRecordsKey = 'chem_solo_records_v1';
  static const _player1NameKey = 'chem_p1_name_v1';
  static const _player2NameKey = 'chem_p2_name_v1';

  static const _customTopicPalette = [
    '#0F766E',
    '#0369A1',
    '#7C3AED',
    '#B45309',
    '#C2410C',
    '#BE123C',
    '#15803D',
    '#4338CA',
  ];

  SharedPreferences? _prefs;
  List<TopicItem> _builtInTopics = [];
  List<QuizQuestion> _builtInQuestions = [];
  List<TopicItem> _customTopics = [];
  List<QuizQuestion> _customQuestions = [];
  Map<String, QuizQuestion> _editedBuiltIn = {};
  Set<String> _deletedBuiltInIds = {};
  List<SoloRecord> _soloRecords = [];

  String _player1Name = 'اللاعب الأول';
  String _player2Name = 'اللاعب الثاني';
  bool _loaded = false;

  bool get isLoaded => _loaded;
  String get player1Name => _player1Name;
  String get player2Name => _player2Name;
  List<SoloRecord> get soloRecords => List.unmodifiable(_soloRecords);

  Future<void> init() async {
    if (_loaded) return;
    _prefs = await SharedPreferences.getInstance();

    final rawAsset = await rootBundle.loadString('assets/data/questions.json');
    final decoded = jsonDecode(rawAsset) as Map<String, dynamic>;
    _builtInTopics = ((decoded['topics'] as List?) ?? [])
        .map((e) => TopicItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _builtInQuestions = ((decoded['questions'] as List?) ?? [])
        .map((e) => QuizQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    _loadOverrides();
    _loaded = true;
    notifyListeners();
  }

  void _loadOverrides() {
    final prefs = _prefs;
    if (prefs == null) return;

    final topicsRaw = prefs.getString(_customTopicsKey);
    if (topicsRaw != null && topicsRaw.isNotEmpty) {
      final list = jsonDecode(topicsRaw) as List;
      _customTopics = list
          .map((e) => TopicItem.fromJson(Map<String, dynamic>.from(e as Map), isCustom: true))
          .toList();
    } else {
      _customTopics = [];
    }

    final customQRaw = prefs.getString(_customQuestionsKey);
    if (customQRaw != null && customQRaw.isNotEmpty) {
      final list = jsonDecode(customQRaw) as List;
      _customQuestions = list
          .map((e) => QuizQuestion.fromJson(Map<String, dynamic>.from(e as Map), isCustom: true))
          .toList();
    } else {
      _customQuestions = [];
    }

    final editedRaw = prefs.getString(_editedBuiltInKey);
    if (editedRaw != null && editedRaw.isNotEmpty) {
      final map = jsonDecode(editedRaw) as Map<String, dynamic>;
      _editedBuiltIn = map.map(
        (k, v) => MapEntry(k, QuizQuestion.fromJson(Map<String, dynamic>.from(v as Map))),
      );
    } else {
      _editedBuiltIn = {};
    }

    final deletedList = prefs.getStringList(_deletedBuiltInIdsKey) ?? [];
    _deletedBuiltInIds = deletedList.toSet();

    final recordsRaw = prefs.getString(_soloRecordsKey);
    if (recordsRaw != null && recordsRaw.isNotEmpty) {
      final list = jsonDecode(recordsRaw) as List;
      _soloRecords = list
          .map((e) => SoloRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else {
      _soloRecords = [];
    }

    _player1Name = prefs.getString(_player1NameKey)?.trim().isNotEmpty == true
        ? prefs.getString(_player1NameKey)!.trim()
        : 'اللاعب الأول';
    _player2Name = prefs.getString(_player2NameKey)?.trim().isNotEmpty == true
        ? prefs.getString(_player2NameKey)!.trim()
        : 'اللاعب الثاني';
  }

  Future<void> _persistBank() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(
      _customTopicsKey,
      jsonEncode(_customTopics.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _customQuestionsKey,
      jsonEncode(_customQuestions.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _editedBuiltInKey,
      jsonEncode(_editedBuiltIn.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await prefs.setStringList(_deletedBuiltInIdsKey, _deletedBuiltInIds.toList());
  }

  List<TopicItem> get allTopics => [..._builtInTopics, ..._customTopics];

  List<QuizQuestion> get allQuestions {
    final result = <QuizQuestion>[];
    for (final q in _builtInQuestions) {
      if (_deletedBuiltInIds.contains(q.id)) continue;
      result.add(_editedBuiltIn[q.id] ?? q);
    }
    result.addAll(_customQuestions);
    return result;
  }

  TopicItem? topicById(String id) {
    for (final t in allTopics) {
      if (t.id == id) return t;
    }
    return null;
  }

  String topicNameById(String id) => topicById(id)?.name ?? 'عام';

  List<QuizQuestion> questionsForTopic(String? topicId) {
    if (topicId == null || topicId == 'all') return allQuestions;
    return allQuestions.where((q) => q.topicId == topicId).toList();
  }

  int countForTopic(String? topicId) => questionsForTopic(topicId).length;

  int get customQuestionsCount => _customQuestions.length;

  List<PreparedQuestion> buildShuffledQuiz({
    required String? topicId,
    required int count,
    Random? random,
  }) {
    final rng = random ?? Random();
    final pool = List<QuizQuestion>.from(questionsForTopic(topicId));
    pool.shuffle(rng);
    final selected = pool.take(count.clamp(1, pool.length)).toList();
    return selected.map((q) => PreparedQuestion.fromSource(q, rng)).toList();
  }

  Future<TopicItem> addTopic({required String name, String grade = 'إضافي'}) async {
    final trimmed = name.trim();
    for (final existing in allTopics) {
      if (existing.name.toLowerCase() == trimmed.toLowerCase()) {
        return existing;
      }
    }
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    final color = _customTopicPalette[allTopics.length % _customTopicPalette.length];
    final topic = TopicItem(
      id: id,
      name: trimmed,
      grade: grade.trim().isEmpty ? 'إضافي' : grade.trim(),
      icon: 'auto_awesome',
      colorHex: color,
      isCustom: true,
    );
    _customTopics.add(topic);
    await _persistBank();
    notifyListeners();
    return topic;
  }

  Future<void> addQuestion({
    required String topicId,
    required String question,
    required List<String> options,
    required int correctIndex,
    String grade = '',
    String explanation = '',
  }) async {
    final q = QuizQuestion(
      id: 'cq_${DateTime.now().microsecondsSinceEpoch}',
      topicId: topicId,
      grade: grade.trim(),
      question: question.trim(),
      options: options.map((e) => e.trim()).toList(),
      correctIndex: correctIndex.clamp(0, 3),
      explanation: explanation.trim(),
      isCustom: true,
    );
    _customQuestions.insert(0, q);
    await _persistBank();
    notifyListeners();
  }

  Future<void> updateQuestion(QuizQuestion updated) async {
    final customIdx = _customQuestions.indexWhere((q) => q.id == updated.id);
    if (customIdx != -1) {
      _customQuestions[customIdx] = updated.copyWith(isCustom: true);
    } else {
      _editedBuiltIn[updated.id] = updated.copyWith(isCustom: false);
    }
    await _persistBank();
    notifyListeners();
  }

  Future<void> deleteQuestion(String id) async {
    final customIdx = _customQuestions.indexWhere((q) => q.id == id);
    if (customIdx != -1) {
      _customQuestions.removeAt(customIdx);
    } else {
      _deletedBuiltInIds.add(id);
      _editedBuiltIn.remove(id);
    }
    await _persistBank();
    notifyListeners();
  }

  Future<void> resetBankToDefault() async {
    _customTopics = [];
    _customQuestions = [];
    _editedBuiltIn = {};
    _deletedBuiltInIds = {};
    await _persistBank();
    notifyListeners();
  }

  String exportJson({bool customOnly = false}) {
    final topics = customOnly ? _customTopics : allTopics;
    final questions = customOnly ? _customQuestions : allQuestions;
    final payload = {
      'version': 1,
      'topics': topics.map((t) => t.toJson()).toList(),
      'questions': questions.map((q) {
        final map = q.toJson();
        map['topic'] = topicNameById(q.topicId);
        return map;
      }).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<String> _resolveOrCreateTopicId(String rawIdOrName, String? gradeHint) async {
    final clean = rawIdOrName.trim();
    if (clean.isEmpty) {
      if (allTopics.isNotEmpty) return allTopics.first.id;
      final t = await addTopic(name: 'أسئلة متنوعة', grade: gradeHint ?? 'إضافي');
      return t.id;
    }
    for (final t in allTopics) {
      if (t.id == clean || t.name.toLowerCase() == clean.toLowerCase()) {
        return t.id;
      }
    }
    final created = await addTopic(name: clean, grade: gradeHint ?? 'إضافي');
    return created.id;
  }

  Future<ImportResult> importFromJson(String rawInput) async {
    final errors = <String>[];
    int addedQuestions = 0;
    final initialTopicCount = allTopics.length;

    dynamic decoded;
    try {
      decoded = jsonDecode(rawInput.trim());
    } catch (e) {
      return ImportResult(
        addedQuestions: 0,
        addedTopics: 0,
        errors: ['صيغة JSON غير صحيحة: تأكد من الأقواس والفواصل وعلامات التنصيص.'],
      );
    }

    List<dynamic> questionList = [];
    if (decoded is List) {
      questionList = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final rawTopics = decoded['topics'];
      if (rawTopics is List) {
        for (final item in rawTopics) {
          if (item is Map) {
            final name = (item['name'] ?? '').toString().trim();
            final id = (item['id'] ?? '').toString().trim();
            final exists = allTopics.any((t) => t.id == id || t.name == name);
            if (!exists && name.isNotEmpty) {
              _customTopics.add(TopicItem(
                id: id.isEmpty ? 'custom_${DateTime.now().microsecondsSinceEpoch}' : id,
                name: name,
                grade: (item['grade'] ?? 'إضافي').toString().trim(),
                icon: (item['icon'] ?? 'auto_awesome').toString().trim(),
                colorHex: (item['color'] ??
                        _customTopicPalette[allTopics.length % _customTopicPalette.length])
                    .toString(),
                isCustom: true,
              ));
            }
          }
        }
      }
      final rawQuestions = decoded['questions'];
      if (rawQuestions is List) {
        questionList = rawQuestions;
      } else {
        // Maybe single question object
        questionList = [decoded];
      }
    } else {
      return const ImportResult(
        addedQuestions: 0,
        addedTopics: 0,
        errors: ['يجب أن يكون النص كائن JSON أو قائمة أسئلة [ ... ].'],
      );
    }

    final existingTexts = allQuestions.map((q) => q.question.trim()).toSet();

    for (var i = 0; i < questionList.length; i++) {
      final entry = questionList[i];
      if (entry is! Map) {
        errors.add('العنصر رقم ${i + 1}: ليس كائن سؤال صحيح.');
        continue;
      }
      final map = Map<String, dynamic>.from(entry);
      final qText = (map['question'] ?? map['text'] ?? map['السؤال'] ?? '').toString().trim();
      final rawOpts = map['options'] ?? map['choices'] ?? map['الخيارات'];
      final opts = rawOpts is List
          ? rawOpts.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];

      if (qText.isEmpty) {
        errors.add('السؤال رقم ${i + 1}: نص السؤال فارغ.');
        continue;
      }
      if (opts.length != 4) {
        errors.add('السؤال رقم ${i + 1}: يجب أن يحتوي على 4 خيارات بالضبط.');
        continue;
      }
      if (existingTexts.contains(qText)) {
        errors.add('السؤال رقم ${i + 1}: مكرر وتم تجاهله.');
        continue;
      }

      final grade = (map['grade'] ?? map['الصف'] ?? map['المقرر'] ?? '').toString().trim();
      final rawTopic = (map['topicId'] ?? map['topic'] ?? map['الموضوع'] ?? '').toString().trim();
      final topicId = await _resolveOrCreateTopicId(rawTopic, grade.isEmpty ? null : grade);

      final rawCorrect =
          map['correctIndex'] ?? map['correct'] ?? map['answerIndex'] ?? map['الإجابة'] ?? 0;
      int correctIdx = 0;
      if (rawCorrect is int) {
        correctIdx = rawCorrect;
      } else if (rawCorrect is String) {
        final s = rawCorrect.trim();
        final letterIdx = ['أ', 'ب', 'ج', 'د'].indexOf(s);
        if (letterIdx != -1) {
          correctIdx = letterIdx;
        } else {
          correctIdx = int.tryParse(s) ?? 0;
        }
      }
      if (correctIdx < 0 || correctIdx > 3) {
        errors.add('السؤال رقم ${i + 1}: رقم الإجابة الصحيحة يجب أن يكون من 0 إلى 3.');
        continue;
      }

      final explanation = (map['explanation'] ?? map['note'] ?? map['الشرح'] ?? '').toString().trim();

      _customQuestions.insert(
        0,
        QuizQuestion(
          id: 'imp_${DateTime.now().microsecondsSinceEpoch}_$i',
          topicId: topicId,
          grade: grade,
          question: qText,
          options: opts,
          correctIndex: correctIdx,
          explanation: explanation,
          isCustom: true,
        ),
      );
      existingTexts.add(qText);
      addedQuestions++;
    }

    await _persistBank();
    notifyListeners();
    return ImportResult(
      addedQuestions: addedQuestions,
      addedTopics: max(0, allTopics.length - initialTopicCount),
      errors: errors,
    );
  }

  Future<ImportResult> importFromCsv(String rawCsv) async {
    final errors = <String>[];
    int addedQuestions = 0;
    final initialTopicCount = allTopics.length;
    final existingTexts = allQuestions.map((q) => q.question.trim()).toSet();

    final lines = rawCsv
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    for (var i = 0; i < lines.length; i++) {
      final cells = _parseCsvLine(lines[i]);
      if (i == 0 &&
          (cells.first.contains('الموضوع') || cells.first.toLowerCase() == 'topic')) {
        continue; // Skip header row
      }
      if (cells.length < 7) {
        errors.add('السطر ${i + 1}: يحتاج 7 أعمدة على الأقل (الموضوع، السؤال، 4 خيارات، رقم الإجابة).');
        continue;
      }

      final topicRaw = cells[0].trim();
      final qText = cells[1].trim();
      final opts = [cells[2].trim(), cells[3].trim(), cells[4].trim(), cells[5].trim()];
      final correctRaw = cells[6].trim();
      final explanation = cells.length >= 8 ? cells[7].trim() : '';
      final grade = cells.length >= 9 ? cells[8].trim() : '';

      if (qText.isEmpty || opts.any((o) => o.isEmpty)) {
        errors.add('السطر ${i + 1}: نص السؤال أو أحد الخيارات فارغ.');
        continue;
      }
      if (existingTexts.contains(qText)) {
        errors.add('السطر ${i + 1}: السؤال مكرر وتم تجاهله.');
        continue;
      }

      int correctIdx;
      final letterIdx = ['أ', 'ب', 'ج', 'د'].indexOf(correctRaw);
      if (letterIdx != -1) {
        correctIdx = letterIdx;
      } else {
        final parsed = int.tryParse(correctRaw);
        if (parsed == null || parsed < 1 || parsed > 4) {
          errors.add('السطر ${i + 1}: رقم الإجابة يجب أن يكون من 1 إلى 4 (أو أ/ب/ج/د).');
          continue;
        }
        correctIdx = parsed - 1;
      }

      final topicId = await _resolveOrCreateTopicId(topicRaw, grade.isEmpty ? null : grade);
      _customQuestions.insert(
        0,
        QuizQuestion(
          id: 'csv_${DateTime.now().microsecondsSinceEpoch}_$i',
          topicId: topicId,
          grade: grade,
          question: qText,
          options: opts,
          correctIndex: correctIdx,
          explanation: explanation,
          isCustom: true,
        ),
      );
      existingTexts.add(qText);
      addedQuestions++;
    }

    await _persistBank();
    notifyListeners();
    return ImportResult(
      addedQuestions: addedQuestions,
      addedTopics: max(0, allTopics.length - initialTopicCount),
      errors: errors,
    );
  }

  List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(ch);
      }
    }
    result.add(buffer.toString());
    return result;
  }

  Future<void> savePlayerNames(String p1, String p2) async {
    _player1Name = p1.trim().isEmpty ? 'اللاعب الأول' : p1.trim();
    _player2Name = p2.trim().isEmpty ? 'اللاعب الثاني' : p2.trim();
    await _prefs?.setString(_player1NameKey, _player1Name);
    await _prefs?.setString(_player2NameKey, _player2Name);
    notifyListeners();
  }

  SoloRecord? bestRecordFor(String topicId, int questionCount) {
    final matching = _soloRecords
        .where((r) => r.topicId == topicId && r.questionCount == questionCount)
        .toList();
    if (matching.isEmpty) return null;
    matching.sort((a, b) {
      final scoreCmp = b.correctCount.compareTo(a.correctCount);
      if (scoreCmp != 0) return scoreCmp;
      return a.totalMs.compareTo(b.totalMs);
    });
    return matching.first;
  }

  Future<bool> saveSoloRecord({
    required String topicId,
    required String topicName,
    required int questionCount,
    required int correctCount,
    required int totalMs,
  }) async {
    final previousBest = bestRecordFor(topicId, questionCount);
    final isNewBest = previousBest == null ||
        correctCount > previousBest.correctCount ||
        (correctCount == previousBest.correctCount && totalMs < previousBest.totalMs);

    final record = SoloRecord(
      id: 'rec_${DateTime.now().microsecondsSinceEpoch}',
      topicId: topicId,
      topicName: topicName,
      questionCount: questionCount,
      correctCount: correctCount,
      totalMs: totalMs,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
    _soloRecords.insert(0, record);
    if (_soloRecords.length > 60) {
      _soloRecords = _soloRecords.sublist(0, 60);
    }
    await _prefs?.setString(
      _soloRecordsKey,
      jsonEncode(_soloRecords.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
    return isNewBest;
  }

  Future<void> clearSoloRecords() async {
    _soloRecords = [];
    await _prefs?.remove(_soloRecordsKey);
    notifyListeners();
  }
}
