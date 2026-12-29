import 'dart:math';

enum QuizMode { solo, versus }

enum VersusStyle { turnByTurn, sameQuestions }

class TopicItem {
  final String id;
  final String name;
  final String grade;
  final String icon;
  final String colorHex;
  final bool isCustom;

  const TopicItem({
    required this.id,
    required this.name,
    this.grade = 'عام',
    this.icon = 'science',
    this.colorHex = '#0F766E',
    this.isCustom = false,
  });

  factory TopicItem.fromJson(Map<String, dynamic> json, {bool isCustom = false}) {
    return TopicItem(
      id: (json['id'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      grade: (json['grade'] ?? 'عام').toString().trim(),
      icon: (json['icon'] ?? 'science').toString().trim(),
      colorHex: (json['color'] ?? json['colorHex'] ?? '#0F766E').toString().trim(),
      isCustom: isCustom || json['isCustom'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'grade': grade,
        'icon': icon,
        'color': colorHex,
        if (isCustom) 'isCustom': true,
      };
}

class QuizQuestion {
  final String id;
  final String topicId;
  final String grade;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final bool isCustom;

  const QuizQuestion({
    required this.id,
    required this.topicId,
    this.grade = '',
    required this.question,
    required this.options,
    required this.correctIndex,
    this.explanation = '',
    this.isCustom = false,
  });

  factory QuizQuestion.fromJson(
    Map<String, dynamic> json, {
    bool isCustom = false,
    String? fallbackTopicId,
  }) {
    final rawOptions = json['options'] ?? json['choices'] ?? json['الخيارات'];
    final opts = <String>[];
    if (rawOptions is List) {
      for (final item in rawOptions) {
        opts.add(item.toString().trim());
      }
    }
    final rawCorrect =
        json['correctIndex'] ?? json['correct'] ?? json['answerIndex'] ?? json['الإجابة'] ?? 0;
    int parsedCorrect = 0;
    if (rawCorrect is int) {
      parsedCorrect = rawCorrect;
    } else if (rawCorrect is String) {
      parsedCorrect = int.tryParse(rawCorrect.trim()) ?? 0;
    }
    return QuizQuestion(
      id: (json['id'] ?? 'q_${DateTime.now().microsecondsSinceEpoch}').toString().trim(),
      topicId: (json['topicId'] ?? fallbackTopicId ?? '').toString().trim(),
      grade: (json['grade'] ?? json['الصف'] ?? json['المقرر'] ?? '').toString().trim(),
      question: (json['question'] ?? json['text'] ?? json['السؤال'] ?? '').toString().trim(),
      options: opts,
      correctIndex: parsedCorrect.clamp(0, opts.isEmpty ? 0 : opts.length - 1),
      explanation: (json['explanation'] ?? json['note'] ?? json['الشرح'] ?? '').toString().trim(),
      isCustom: isCustom || json['isCustom'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'topicId': topicId,
        'grade': grade,
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'explanation': explanation,
        if (isCustom) 'isCustom': true,
      };

  QuizQuestion copyWith({
    String? id,
    String? topicId,
    String? grade,
    String? question,
    List<String>? options,
    int? correctIndex,
    String? explanation,
    bool? isCustom,
  }) {
    return QuizQuestion(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      grade: grade ?? this.grade,
      question: question ?? this.question,
      options: options ?? this.options,
      correctIndex: correctIndex ?? this.correctIndex,
      explanation: explanation ?? this.explanation,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

class PreparedQuestion {
  final QuizQuestion source;
  final List<String> shuffledOptions;
  final int correctShuffledIndex;

  const PreparedQuestion({
    required this.source,
    required this.shuffledOptions,
    required this.correctShuffledIndex,
  });

  factory PreparedQuestion.fromSource(QuizQuestion q, Random rng) {
    final indices = List<int>.generate(q.options.length, (i) => i);
    indices.shuffle(rng);
    final shuffled = indices.map((i) => q.options[i]).toList();
    final mappedCorrect = indices.indexOf(q.correctIndex);
    return PreparedQuestion(
      source: q,
      shuffledOptions: shuffled,
      correctShuffledIndex: mappedCorrect,
    );
  }
}

class AnswerRecord {
  final PreparedQuestion prepared;
  final int selectedIndex;
  final bool isCorrect;
  final int elapsedMs;
  final int playerIndex; // 0 for solo / player 1, 1 for player 2

  const AnswerRecord({
    required this.prepared,
    required this.selectedIndex,
    required this.isCorrect,
    required this.elapsedMs,
    this.playerIndex = 0,
  });
}

class SoloRecord {
  final String id;
  final String topicId; // 'all' for random
  final String topicName;
  final int questionCount;
  final int correctCount;
  final int totalMs;
  final int timestampMs;

  const SoloRecord({
    required this.id,
    required this.topicId,
    required this.topicName,
    required this.questionCount,
    required this.correctCount,
    required this.totalMs,
    required this.timestampMs,
  });

  double get accuracy => questionCount == 0 ? 0 : (correctCount / questionCount) * 100;

  factory SoloRecord.fromJson(Map<String, dynamic> json) => SoloRecord(
        id: (json['id'] ?? '').toString(),
        topicId: (json['topicId'] ?? 'all').toString(),
        topicName: (json['topicName'] ?? 'عشوائي').toString(),
        questionCount: (json['questionCount'] as num?)?.toInt() ?? 0,
        correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
        totalMs: (json['totalMs'] as num?)?.toInt() ?? 0,
        timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'topicId': topicId,
        'topicName': topicName,
        'questionCount': questionCount,
        'correctCount': correctCount,
        'totalMs': totalMs,
        'timestampMs': timestampMs,
      };
}

class QuizSessionConfig {
  final QuizMode mode;
  final VersusStyle versusStyle;
  final String? topicId; // null => random from all topics
  final String topicLabel;
  final int questionCount;
  final String player1Name;
  final String player2Name;

  const QuizSessionConfig({
    required this.mode,
    this.versusStyle = VersusStyle.turnByTurn,
    required this.topicId,
    required this.topicLabel,
    required this.questionCount,
    this.player1Name = 'اللاعب الأول',
    this.player2Name = 'اللاعب الثاني',
  });
}

class QuizSessionResult {
  final QuizSessionConfig config;
  final List<AnswerRecord> records;
  final int p1Ms;
  final int p2Ms;
  final bool isNewBestTime;

  const QuizSessionResult({
    required this.config,
    required this.records,
    required this.p1Ms,
    this.p2Ms = 0,
    this.isNewBestTime = false,
  });

  List<AnswerRecord> get p1Records => records.where((r) => r.playerIndex == 0).toList();
  List<AnswerRecord> get p2Records => records.where((r) => r.playerIndex == 1).toList();

  int get p1Correct => p1Records.where((r) => r.isCorrect).length;
  int get p2Correct => p2Records.where((r) => r.isCorrect).length;

  /// Returns 0 if Player 1 wins, 1 if Player 2 wins, 2 if complete tie.
  int get versusWinner {
    if (p1Correct > p2Correct) return 0;
    if (p2Correct > p1Correct) return 1;
    if (p1Ms < p2Ms) return 0;
    if (p2Ms < p1Ms) return 1;
    return 2;
  }

  bool get wonBySpeed => p1Correct == p2Correct && p1Ms != p2Ms;
}
