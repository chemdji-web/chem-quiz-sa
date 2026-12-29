import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/question_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'quiz_screen.dart';

class ResultScreen extends StatefulWidget {
  final QuestionRepository repo;
  final QuizSessionResult result;

  const ResultScreen({super.key, required this.repo, required this.result});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _showReview = false;

  void _playAgain() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizScreen(repo: widget.repo, config: widget.result.config),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;
    final isSolo = res.config.mode == QuizMode.solo;

    return Scaffold(
      appBar: AppBar(
        title: Text(isSolo ? 'نتيجة المسابقة' : 'نتيجة التحدي'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (isSolo) _buildSoloSummary(res) else _buildVersusSummary(res),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _playAgain,
                        icon: const Icon(Icons.replay_rounded),
                        label: Text(isSolo ? 'إعادة المحاولة' : 'مباراة جديدة'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        icon: const Icon(Icons.home_rounded),
                        label: const Text('الرئيسية'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _showReview = !_showReview),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.fact_check_rounded, color: AppColors.primary, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'مراجعة الإجابات والشرح (${res.records.length})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          _showReview ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showReview) ...[
                  const SizedBox(height: 10),
                  ...List.generate(
                    res.records.length,
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildReviewCard(res.records[i], i, !isSolo),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSoloSummary(QuizSessionResult res) {
    final total = res.config.questionCount;
    final correct = res.p1Correct;
    final wrong = total - correct;
    final pct = total == 0 ? 0 : ((correct / total) * 100).round();
    final avgMs = total == 0 ? 0 : res.p1Ms ~/ total;

    String headline = 'أحسنت!';
    IconData icon = Icons.verified_rounded;
    Color tone = AppColors.primary;
    if (pct >= 90) {
      headline = 'أداء ممتاز جداً!';
      icon = Icons.workspace_premium_rounded;
    } else if (pct >= 70) {
      headline = 'عمل رائع!';
      icon = Icons.emoji_events_rounded;
    } else if (pct < 50) {
      headline = 'محاولة جيدة، واصل التدريب!';
      icon = Icons.school_rounded;
      tone = AppColors.amber;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          if (res.isNewBestTime)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.amberBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.45)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded, color: AppColors.amber, size: 18),
                  SizedBox(width: 5),
                  Text(
                    'رقم قياسي جديد!',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: tone, size: 40),
          ),
          const SizedBox(height: 10),
          Text(
            headline,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            res.config.topicLabel,
            style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    const Text(
                      'النتيجة',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$correct / $total ($pct%)',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
                Container(width: 1, height: 36, color: AppColors.primary.withValues(alpha: 0.25)),
                Column(
                  children: [
                    const Text(
                      'الزمن الكلي',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatStopwatch(res.p1Ms),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _miniStat('صحيحة', '$correct', AppColors.correct, AppColors.correctBg)),
              const SizedBox(width: 8),
              Expanded(child: _miniStat('خاطئة', '$wrong', AppColors.wrong, AppColors.wrongBg)),
              const SizedBox(width: 8),
              Expanded(
                child: _miniStat(
                  'متوسط السؤال',
                  formatSecondsCompact(avgMs),
                  AppColors.primary,
                  AppColors.background,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVersusSummary(QuizSessionResult res) {
    final winner = res.versusWinner;
    final p1Win = winner == 0;
    final p2Win = winner == 1;
    final isTie = winner == 2;
    final perPlayer = res.config.questionCount;

    final bannerColor = isTie
        ? AppColors.amber
        : (p1Win ? AppColors.player1 : AppColors.player2);
    final winnerName = p1Win ? res.config.player1Name : res.config.player2Name;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: bannerColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isTie ? Icons.handshake_rounded : Icons.emoji_events_rounded,
              color: bannerColor,
              size: 40,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isTie ? 'تعادل كامل!' : 'الفائز: $winnerName',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: bannerColor,
            ),
          ),
          if (!isTie && res.wonBySpeed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.amberBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'تعادل في النقاط — حُسم الفوز بفارق السرعة!',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '${res.config.topicLabel} • $perPlayer أسئلة لكل لاعب',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _versusPlayerCard(
                  name: res.config.player1Name,
                  correct: res.p1Correct,
                  total: perPlayer,
                  ms: res.p1Ms,
                  color: AppColors.player1,
                  isWinner: p1Win,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _versusPlayerCard(
                  name: res.config.player2Name,
                  correct: res.p2Correct,
                  total: perPlayer,
                  ms: res.p2Ms,
                  color: AppColors.player2,
                  isWinner: p2Win,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _versusPlayerCard({
    required String name,
    required int correct,
    required int total,
    required int ms,
    required Color color,
    required bool isWinner,
  }) {
    final avgMs = total == 0 ? 0 : ms ~/ total;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isWinner ? color.withValues(alpha: 0.08) : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWinner ? color : AppColors.border,
          width: isWinner ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          if (isWinner)
            Icon(Icons.workspace_premium_rounded, color: color, size: 22)
          else
            const SizedBox(height: 22),
          const SizedBox(height: 2),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            '$correct / $total',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'الزمن: ${formatStopwatch(ms)}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            'المتوسط: ${formatSecondsCompact(avgMs)}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(AnswerRecord rec, int idx, bool showPlayer) {
    final q = rec.prepared.source;
    final chosenText = rec.prepared.shuffledOptions[rec.selectedIndex];
    final correctText = rec.prepared.shuffledOptions[rec.prepared.correctShuffledIndex];
    final playerName = rec.playerIndex == 0 ? widget.result.config.player1Name : widget.result.config.player2Name;
    final playerColor = rec.playerIndex == 0 ? AppColors.player1 : AppColors.player2;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (rec.isCorrect ? AppColors.correct : AppColors.wrong).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                rec.isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: rec.isCorrect ? AppColors.correct : AppColors.wrong,
                size: 20,
              ),
              const SizedBox(width: 6),
              Text(
                'سؤال ${idx + 1}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              if (showPlayer) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: playerColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    playerName,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: playerColor),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                formatSecondsCompact(rec.elapsedMs),
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            q.question,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.45),
          ),
          const SizedBox(height: 6),
          if (!rec.isCorrect)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                'إجابتك: $chosenText',
                style: const TextStyle(fontSize: 13, color: AppColors.wrong, fontWeight: FontWeight.w600),
              ),
            ),
          Text(
            'الإجابة الصحيحة: $correctText',
            style: const TextStyle(fontSize: 13, color: AppColors.correct, fontWeight: FontWeight.w700),
          ),
          if (q.explanation.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              q.explanation,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
