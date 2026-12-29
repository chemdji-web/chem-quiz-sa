import 'dart:math';
import 'dart:ui' show TextDirection;

import 'package:chem_quiz_sa/models/models.dart';
import 'package:chem_quiz_sa/services/question_repository.dart';
import 'package:chem_quiz_sa/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('loads built-in Saudi chemistry question bank with 7 topics and 98 questions', () async {
    final repo = QuestionRepository();
    await repo.init();

    expect(repo.allTopics.length, 7);
    expect(repo.allQuestions.length, 98);
    for (final q in repo.allQuestions) {
      expect(q.options.length, 4, reason: 'Question ${q.id} should have 4 options');
      expect(q.correctIndex, inInclusiveRange(0, 3));
    }

    final organicOnly = repo.buildShuffledQuiz(topicId: 'organic', count: 5, random: Random(7));
    expect(organicOnly.length, 5);
    for (final pq in organicOnly) {
      expect(pq.source.topicId, 'organic');
      expect(
        pq.shuffledOptions[pq.correctShuffledIndex],
        pq.source.options[pq.source.correctIndex],
      );
    }
  });

  test('supports adding questions, JSON/CSV bulk import, and duplicate detection', () async {
    final repo = QuestionRepository();
    await repo.init();
    final initialCount = repo.allQuestions.length;

    await repo.addQuestion(
      topicId: 'matter',
      question: 'ما الرمز الكيميائي للفضة؟',
      options: ['Ag', 'Au', 'Si', 'Sn'],
      correctIndex: 0,
      grade: 'كيمياء 1',
      explanation: 'الرمز Ag من الكلمة اللاتينية Argentum.',
    );
    expect(repo.allQuestions.length, initialCount + 1);

    final jsonImport = await repo.importFromJson('''[
      {
        "topic": "الكيمياء النووية",
        "grade": "كيمياء 3",
        "question": "ما الشحنة الكهربائية لأشعة جاما؟",
        "options": ["متعادلة (صفر)", "موجبة +2", "سالبة -1", "موجبة +1"],
        "correctIndex": 0,
        "explanation": "أشعة جاما موجات كهرومغناطيسية عديمة الشحنة."
      },
      {
        "topic": "المادة وتغيراتها",
        "question": "ما الرمز الكيميائي للفضة؟",
        "options": ["Ag", "Au", "Si", "Sn"],
        "correctIndex": 0
      }
    ]''');
    expect(jsonImport.addedQuestions, 1);
    expect(jsonImport.addedTopics, 1);
    expect(jsonImport.errors.length, 1); // duplicate ignored

    final csvImport = await repo.importFromCsv('''الموضوع,السؤال,الخيار1,الخيار2,الخيار3,الخيار4,الإجابة,الشرح
الذرة والجدول الدوري,ما الرمز الكيميائي لعنصر الحديد؟,Fe,Ir,In,I,1,رمزه Fe من Ferrum''');
    expect(csvImport.addedQuestions, 1);
    expect(repo.allQuestions.length, initialCount + 3);

    final exported = repo.exportJson();
    expect(exported.contains('ما الرمز الكيميائي لعنصر الحديد؟'), isTrue);
  });

  test('versus tie-breaker awards win by higher score then faster time', () {
    const cfg = QuizSessionConfig(
      mode: QuizMode.versus,
      topicId: null,
      topicLabel: 'عشوائي',
      questionCount: 5,
      player1Name: 'أحمد',
      player2Name: 'خالد',
    );
    const q = QuizQuestion(
      id: 't1',
      topicId: 'matter',
      question: 'سؤال؟',
      options: ['1', '2', '3', '4'],
      correctIndex: 0,
    );
    const pq = PreparedQuestion(
      source: q,
      shuffledOptions: ['1', '2', '3', '4'],
      correctShuffledIndex: 0,
    );

    final tiedScoreFastP2 = QuizSessionResult(
      config: cfg,
      records: const [
        AnswerRecord(prepared: pq, selectedIndex: 0, isCorrect: true, elapsedMs: 5000, playerIndex: 0),
        AnswerRecord(prepared: pq, selectedIndex: 0, isCorrect: true, elapsedMs: 3000, playerIndex: 1),
      ],
      p1Ms: 5000,
      p2Ms: 3000,
    );
    expect(tiedScoreFastP2.versusWinner, 1);
    expect(tiedScoreFastP2.wonBySpeed, isTrue);

    final exactTie = QuizSessionResult(
      config: cfg,
      records: const [
        AnswerRecord(prepared: pq, selectedIndex: 0, isCorrect: true, elapsedMs: 4000, playerIndex: 0),
        AnswerRecord(prepared: pq, selectedIndex: 0, isCorrect: true, elapsedMs: 4000, playerIndex: 1),
      ],
      p1Ms: 4000,
      p2Ms: 4000,
    );
    expect(exactTie.versusWinner, 2);
  });

  test('solo records track personal best accurately', () async {
    final repo = QuestionRepository();
    await repo.init();

    final first = await repo.saveSoloRecord(
      topicId: 'matter',
      topicName: 'المادة وتغيراتها',
      questionCount: 5,
      correctCount: 4,
      totalMs: 25000,
    );
    expect(first, isTrue);

    final slower = await repo.saveSoloRecord(
      topicId: 'matter',
      topicName: 'المادة وتغيراتها',
      questionCount: 5,
      correctCount: 4,
      totalMs: 30000,
    );
    expect(slower, isFalse);

    final faster = await repo.saveSoloRecord(
      topicId: 'matter',
      topicName: 'المادة وتغيراتها',
      questionCount: 5,
      correctCount: 4,
      totalMs: 18500,
    );
    expect(faster, isTrue);
    expect(repo.bestRecordFor('matter', 5)?.totalMs, 18500);
  });

  test('smart bidi direction and stopwatch formatting', () {
    expect(smartTextDirection('Al₂O₃'), TextDirection.ltr);
    expect(smartTextDirection('1s² 2s² 2p⁴'), TextDirection.ltr);
    expect(smartTextDirection('ΔH < 0'), TextDirection.ltr);
    expect(smartTextDirection('الرابطة الأيونية'), TextDirection.rtl);
    expect(formatStopwatch(75400), '01:15.4');
    expect(formatSecondsCompact(12400), '12.4 ث');
    expect(formatSecondsCompact(65200), '1 د 5.2 ث');
  });
}
