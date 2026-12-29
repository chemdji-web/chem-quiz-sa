import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/question_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'result_screen.dart';

class QuizScreen extends StatefulWidget {
  final QuestionRepository repo;
  final QuizSessionConfig config;

  const QuizScreen({super.key, required this.repo, required this.config});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final List<PreparedQuestion> _roundQuestions;
  late final List<PreparedQuestion> _sharedBaseQuestions;

  final List<AnswerRecord> _records = [];
  int _stepIndex = 0; // For solo or turnByTurn: index into _roundQuestions; for sameQuestions: index per round
  int _activePlayer = 0; // 0 = Solo/P1, 1 = P2
  int _p1ElapsedMs = 0;
  int _p2ElapsedMs = 0;
  int _p1Score = 0;
  int _p2Score = 0;

  int? _selectedOption;
  bool _answered = false;
  bool _showingHandoff = false;

  Timer? _ticker;
  int _questionStartEpochMs = 0;
  int _currentQuestionElapsedMs = 0;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  void _initSession() {
    final cfg = widget.config;
    if (cfg.mode == QuizMode.solo) {
      _roundQuestions = widget.repo.buildShuffledQuiz(
        topicId: cfg.topicId,
        count: cfg.questionCount,
      );
      _sharedBaseQuestions = [];
      _activePlayer = 0;
    } else if (cfg.versusStyle == VersusStyle.turnByTurn) {
      _roundQuestions = widget.repo.buildShuffledQuiz(
        topicId: cfg.topicId,
        count: cfg.questionCount * 2,
      );
      _sharedBaseQuestions = [];
      _activePlayer = 0;
    } else {
      // Same questions for both players (options freshly shuffled per round)
      final base = widget.repo.buildShuffledQuiz(
        topicId: cfg.topicId,
        count: cfg.questionCount,
      );
      _sharedBaseQuestions = base;
      _roundQuestions = base;
      _activePlayer = 0;
    }
    _startQuestionTimer();
  }

  PreparedQuestion get _currentQuestion => _roundQuestions[_stepIndex];

  int get _totalStepsInCurrentView => _roundQuestions.length;

  void _startQuestionTimer() {
    _ticker?.cancel();
    _questionStartEpochMs = DateTime.now().millisecondsSinceEpoch;
    _currentQuestionElapsedMs = 0;
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _answered || _showingHandoff) return;
      setState(() {
        _currentQuestionElapsedMs = DateTime.now().millisecondsSinceEpoch - _questionStartEpochMs;
      });
    });
  }

  void _stopQuestionTimer() {
    _ticker?.cancel();
    _currentQuestionElapsedMs = DateTime.now().millisecondsSinceEpoch - _questionStartEpochMs;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _selectOption(int index) {
    if (_answered || _showingHandoff) return;
    _stopQuestionTimer();
    final elapsed = _currentQuestionElapsedMs < 0 ? 0 : _currentQuestionElapsedMs;
    final isCorrect = index == _currentQuestion.correctShuffledIndex;

    setState(() {
      _selectedOption = index;
      _answered = true;
      if (_activePlayer == 0) {
        _p1ElapsedMs += elapsed;
        if (isCorrect) _p1Score++;
      } else {
        _p2ElapsedMs += elapsed;
        if (isCorrect) _p2Score++;
      }
      _records.add(AnswerRecord(
        prepared: _currentQuestion,
        selectedIndex: index,
        isCorrect: isCorrect,
        elapsedMs: elapsed,
        playerIndex: _activePlayer,
      ));
    });
  }

  Future<void> _goNext() async {
    final cfg = widget.config;
    final isLastInRound = _stepIndex + 1 >= _roundQuestions.length;

    if (cfg.mode == QuizMode.versus &&
        cfg.versusStyle == VersusStyle.sameQuestions &&
        isLastInRound &&
        _activePlayer == 0) {
      // Prepare Round 2 for Player 2 with same questions (freshly shuffled options)
      final rng = Random();
      final p2List = _sharedBaseQuestions
          .map((pq) => PreparedQuestion.fromSource(pq.source, rng))
          .toList();
      setState(() {
        _activePlayer = 1;
        _roundQuestions
          ..clear()
          ..addAll(p2List);
        _stepIndex = 0;
        _selectedOption = null;
        _answered = false;
        _showingHandoff = true;
      });
      return;
    }

    if (isLastInRound) {
      await _finishSession();
      return;
    }

    setState(() {
      _stepIndex++;
      _selectedOption = null;
      _answered = false;
      if (cfg.mode == QuizMode.versus && cfg.versusStyle == VersusStyle.turnByTurn) {
        _activePlayer = _stepIndex % 2;
      }
    });
    _startQuestionTimer();
  }

  void _startRound2() {
    setState(() => _showingHandoff = false);
    _startQuestionTimer();
  }

  Future<void> _finishSession() async {
    _ticker?.cancel();
    bool isNewBest = false;
    if (widget.config.mode == QuizMode.solo) {
      isNewBest = await widget.repo.saveSoloRecord(
        topicId: widget.config.topicId ?? 'all',
        topicName: widget.config.topicLabel,
        questionCount: widget.config.questionCount,
        correctCount: _p1Score,
        totalMs: _p1ElapsedMs,
      );
    }

    final result = QuizSessionResult(
      config: widget.config,
      records: _records,
      p1Ms: _p1ElapsedMs,
      p2Ms: _p2ElapsedMs,
      isNewBestTime: isNewBest,
    );

    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(repo: widget.repo, result: result),
      ),
    );
  }

  Future<bool> _confirmExit() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنهاء المسابقة؟', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text('هل تريد الخروج والعودة للصفحة الرئيسية؟ سيتم فقدان التقدم الحالي.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('متابعة اللعب')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.wrong),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final activeAccent = _activePlayer == 0 ? AppColors.player1 : AppColors.player2;
    final liveP1Ms = _p1ElapsedMs + (!_answered && !_showingHandoff && _activePlayer == 0 ? _currentQuestionElapsedMs : 0);
    final liveP2Ms = _p2ElapsedMs + (!_answered && !_showingHandoff && _activePlayer == 1 ? _currentQuestionElapsedMs : 0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final exit = await _confirmExit();
        if (exit && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _showingHandoff
                  ? _buildHandoffView()
                  : Column(
                      children: [
                        _buildTopBar(activeAccent, liveP1Ms),
                        if (cfg.mode == QuizMode.versus)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: _buildVersusScoreboard(liveP1Ms, liveP2Ms),
                          ),
                        _buildProgressBar(activeAccent),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                            children: [
                              if (cfg.mode == QuizMode.versus)
                                _buildTurnBanner(activeAccent),
                              _buildQuestionCard(activeAccent),
                              const SizedBox(height: 14),
                              ...List.generate(
                                _currentQuestion.shuffledOptions.length,
                                (i) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _buildOptionTile(i, activeAccent),
                                ),
                              ),
                              if (_answered && _currentQuestion.source.explanation.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                _buildExplanationBox(),
                              ],
                            ],
                          ),
                        ),
                        if (_answered) _buildNextButton(activeAccent),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(Color activeAccent, int liveSoloMs) {
    final isLast = _stepIndex + 1 >= _totalStepsInCurrentView;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () async {
              final exit = await _confirmExit();
              if (exit && mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.close_rounded),
            tooltip: 'خروج',
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  widget.config.mode == QuizMode.versus &&
                          widget.config.versusStyle == VersusStyle.sameQuestions
                      ? 'الجولة ${_activePlayer + 1}: ${_stepIndex + 1} / $_totalStepsInCurrentView'
                      : 'السؤال ${_stepIndex + 1} من $_totalStepsInCurrentView',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  widget.config.topicLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: _answered ? AppColors.background : activeAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _answered ? AppColors.border : activeAccent.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 17,
                  color: _answered ? AppColors.textMuted : activeAccent,
                ),
                const SizedBox(width: 5),
                Text(
                  formatStopwatch(
                    widget.config.mode == QuizMode.solo
                        ? liveSoloMs
                        : _currentQuestionElapsedMs,
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: _answered ? AppColors.textMuted : activeAccent,
                  ),
                ),
              ],
            ),
          ),
          if (isLast && widget.config.mode == QuizMode.solo) const SizedBox(width: 2),
        ],
      ),
    );
  }

  Widget _buildProgressBar(Color accent) {
    final progress = (_stepIndex + (_answered ? 1 : 0)) / _totalStepsInCurrentView;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          minHeight: 6,
          backgroundColor: AppColors.border.withValues(alpha: 0.6),
          valueColor: AlwaysStoppedAnimation<Color>(accent),
        ),
      ),
    );
  }

  Widget _buildVersusScoreboard(int liveP1Ms, int liveP2Ms) {
    return Row(
      children: [
        Expanded(
          child: _playerChip(
            name: widget.config.player1Name,
            score: _p1Score,
            ms: liveP1Ms,
            color: AppColors.player1,
            active: _activePlayer == 0,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _playerChip(
            name: widget.config.player2Name,
            score: _p2Score,
            ms: liveP2Ms,
            color: AppColors.player2,
            active: _activePlayer == 1,
          ),
        ),
      ],
    );
  }

  Widget _playerChip({
    required String name,
    required int score,
    required int ms,
    required Color color,
    required bool active,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.1) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? color : AppColors.border,
          width: active ? 1.8 : 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: active ? color : AppColors.background,
            child: Text(
              '$score',
              style: TextStyle(
                color: active ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: active ? color : AppColors.textPrimary,
                  ),
                ),
                Text(
                  formatSecondsCompact(ms),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTurnBanner(Color accent) {
    final name = _activePlayer == 0 ? widget.config.player1Name : widget.config.player2Name;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.person_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 6),
          Text(
            'دور: $name',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(Color accent) {
    final q = _currentQuestion.source;
    final topic = widget.repo.topicById(q.topicId);
    final topicColor = topic != null ? parseHexColor(topic.colorHex) : accent;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: topicColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  topic?.name ?? 'كيمياء',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: topicColor,
                  ),
                ),
              ),
              if (q.grade.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    q.grade,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            q.question,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionTile(int index, Color accent) {
    final text = _currentQuestion.shuffledOptions[index];
    final isCorrectOption = index == _currentQuestion.correctShuffledIndex;
    final isSelected = _selectedOption == index;

    Color bgColor = AppColors.surface;
    Color borderColor = AppColors.border;
    Color labelBg = AppColors.background;
    Color labelFg = AppColors.textSecondary;
    Widget? trailing;

    if (_answered) {
      if (isCorrectOption) {
        bgColor = AppColors.correctBg;
        borderColor = AppColors.correct;
        labelBg = AppColors.correct;
        labelFg = Colors.white;
        trailing = const Icon(Icons.check_circle_rounded, color: AppColors.correct, size: 22);
      } else if (isSelected) {
        bgColor = AppColors.wrongBg;
        borderColor = AppColors.wrong;
        labelBg = AppColors.wrong;
        labelFg = Colors.white;
        trailing = const Icon(Icons.cancel_rounded, color: AppColors.wrong, size: 22);
      }
    }

    final textDir = smartTextDirection(text);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _answered ? null : () => _selectOption(index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: (_answered && (isCorrectOption || isSelected)) ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: labelBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  arabicOptionLabels[index],
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: labelFg,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Directionality(
                  textDirection: textDir,
                  child: Text(
                    text,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExplanationBox() {
    final isRight = _selectedOption == _currentQuestion.correctShuffledIndex;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isRight ? AppColors.correctBg.withValues(alpha: 0.65) : AppColors.amberBg.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isRight ? AppColors.correct : AppColors.amber).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_rounded,
            color: isRight ? AppColors.correct : AppColors.amber,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRight ? 'إجابة صحيحة!' : 'الإجابة الصحيحة موضحة بالأخضر',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isRight ? AppColors.correct : const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _currentQuestion.source.explanation,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextButton(Color accent) {
    final isLastInRound = _stepIndex + 1 >= _roundQuestions.length;
    String label = 'السؤال التالي';
    if (isLastInRound) {
      if (widget.config.mode == QuizMode.versus &&
          widget.config.versusStyle == VersusStyle.sameQuestions &&
          _activePlayer == 0) {
        label = 'تسليم الجهاز لـ ${widget.config.player2Name}';
      } else {
        label = 'عرض النتيجة النهائية';
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: _goNext,
          icon: Icon(isLastInRound ? Icons.flag_rounded : Icons.arrow_back_rounded),
          label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  Widget _buildHandoffView() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: AppColors.player2Bg,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.swap_horiz_rounded, color: AppColors.player2, size: 46),
          ),
          const SizedBox(height: 20),
          Text(
            'أنهى ${widget.config.player1Name} جولته!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'الزمن المسجل: ${formatSecondsCompact(_p1ElapsedMs)}\nسلّم الجهاز الآن إلى ${widget.config.player2Name} ليجيب عن نفس الأسئلة.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.player2),
              onPressed: _startRound2,
              icon: const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(
                'أنا ${widget.config.player2Name} — ابدأ جولتي',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
