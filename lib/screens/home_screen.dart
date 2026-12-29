import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/question_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'question_bank_screen.dart';
import 'quiz_screen.dart';
import 'records_screen.dart';

class HomeScreen extends StatefulWidget {
  final QuestionRepository repo;

  const HomeScreen({super.key, required this.repo});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  QuizMode _mode = QuizMode.solo;
  VersusStyle _versusStyle = VersusStyle.turnByTurn;
  bool _isRandomAll = true;
  String? _selectedTopicId;
  int _soloCount = 10;
  int _versusPerPlayerCount = 5;

  late final TextEditingController _p1Controller;
  late final TextEditingController _p2Controller;

  @override
  void initState() {
    super.initState();
    _p1Controller = TextEditingController(text: widget.repo.player1Name);
    _p2Controller = TextEditingController(text: widget.repo.player2Name);
    widget.repo.addListener(_onRepoChange);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_onRepoChange);
    _p1Controller.dispose();
    _p2Controller.dispose();
    super.dispose();
  }

  void _onRepoChange() {
    if (!mounted) return;
    if (!_isRandomAll &&
        _selectedTopicId != null &&
        widget.repo.topicById(_selectedTopicId!) == null) {
      _selectedTopicId = null;
      _isRandomAll = true;
    }
    setState(() {});
  }

  int get _availableCount {
    if (_isRandomAll || _selectedTopicId == null) {
      return widget.repo.allQuestions.length;
    }
    return widget.repo.countForTopic(_selectedTopicId);
  }

  int get _maxVersusPerPlayer {
    if (_availableCount == 0) return 0;
    return _versusStyle == VersusStyle.turnByTurn
        ? _availableCount ~/ 2
        : _availableCount;
  }

  int get _effectiveSoloCount {
    if (_availableCount == 0) return 0;
    return _soloCount.clamp(1, _availableCount);
  }

  int get _effectiveVersusPerPlayer {
    final maxP = _maxVersusPerPlayer;
    if (maxP == 0) return 0;
    return _versusPerPlayerCount.clamp(1, maxP);
  }

  List<int> _soloCountOptions() {
    final avail = _availableCount;
    final presets = [5, 10, 15, 20].where((n) => n < avail).toList();
    if (avail > 0) presets.add(avail);
    return presets.isEmpty ? [0] : presets;
  }

  List<int> _versusCountOptions() {
    final maxP = _maxVersusPerPlayer;
    final presets = [3, 5, 7, 10].where((n) => n < maxP).toList();
    if (maxP > 0) presets.add(maxP);
    return presets.isEmpty ? [0] : presets;
  }

  Future<void> _startQuiz() async {
    final avail = _availableCount;
    if (avail == 0) {
      _showNotice('لا توجد أسئلة متاحة في هذا الاختيار. أضف أسئلة من بنك الأسئلة أولاً.');
      return;
    }

    if (_mode == QuizMode.versus &&
        _versusStyle == VersusStyle.turnByTurn &&
        avail < 2) {
      _showNotice('يتطلب التناوب سؤالاً واحداً على الأقل لكل لاعب (سؤالان كحد أدنى).');
      return;
    }

    if (!_isRandomAll && _selectedTopicId == null) {
      _showNotice('يرجى اختيار موضوع محدد أو التبديل إلى الوضع العشوائي.');
      return;
    }

    final p1 = _p1Controller.text.trim().isEmpty ? 'اللاعب الأول' : _p1Controller.text.trim();
    final p2 = _p2Controller.text.trim().isEmpty ? 'اللاعب الثاني' : _p2Controller.text.trim();
    if (_mode == QuizMode.versus) {
      await widget.repo.savePlayerNames(p1, p2);
    }

    final topicLabel = _isRandomAll || _selectedTopicId == null
        ? 'عشوائي (كل المواضيع)'
        : widget.repo.topicNameById(_selectedTopicId!);

    final config = QuizSessionConfig(
      mode: _mode,
      versusStyle: _versusStyle,
      topicId: _isRandomAll ? null : _selectedTopicId,
      topicLabel: topicLabel,
      questionCount: _mode == QuizMode.solo ? _effectiveSoloCount : _effectiveVersusPerPlayer,
      player1Name: p1,
      player2Name: p2,
    );

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuizScreen(repo: widget.repo, config: config),
      ),
    );
  }

  void _showNotice(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final topics = widget.repo.allTopics;
    final totalQuestions = widget.repo.allQuestions.length;
    final canStart = _mode == QuizMode.solo
        ? _effectiveSoloCount > 0
        : _effectiveVersusPerPlayer > 0;

    final selectedTopicBest = (_mode == QuizMode.solo && _effectiveSoloCount > 0)
        ? widget.repo.bestRecordFor(
            _isRandomAll || _selectedTopicId == null ? 'all' : _selectedTopicId!,
            _effectiveSoloCount,
          )
        : null;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    children: [
                      _buildHeader(totalQuestions),
                      const SizedBox(height: 18),
                      _sectionTitle('طريقة اللعب', Icons.sports_esports_rounded),
                      const SizedBox(height: 10),
                      _buildModeSelector(),
                      if (_mode == QuizMode.versus) ...[
                        const SizedBox(height: 12),
                        _buildVersusOptions(),
                      ],
                      const SizedBox(height: 20),
                      _sectionTitle('مصدر الأسئلة', Icons.library_books_rounded),
                      const SizedBox(height: 10),
                      _buildSourceSelector(totalQuestions),
                      if (!_isRandomAll) ...[
                        const SizedBox(height: 10),
                        _buildTopicsGrid(topics),
                      ],
                      const SizedBox(height: 20),
                      _sectionTitle(
                        _mode == QuizMode.solo
                            ? 'عدد الأسئلة'
                            : 'عدد الأسئلة لكل لاعب',
                        Icons.format_list_numbered_rounded,
                      ),
                      const SizedBox(height: 10),
                      _buildCountSelector(),
                      if (_mode == QuizMode.versus && _effectiveVersusPerPlayer > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          _versusStyle == VersusStyle.turnByTurn
                              ? 'الإجمالي في المسابقة: ${formatQuestionCount(_effectiveVersusPerPlayer * 2)} بالتناوب (الفائز بالنقاط ثم الأسرع زمناً)'
                              : 'يجيب كل لاعب على نفس ${formatQuestionCount(_effectiveVersusPerPlayer)} في جولتين منفصلتين',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (selectedTopicBest != null) ...[
                        const SizedBox(height: 14),
                        _buildBestTimeBadge(selectedTopicBest),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            _buildBottomStartBar(canStart),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(int totalQuestions) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 52,
              height: 52,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مسابقة الكيمياء',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'المناهج السعودية • $totalQuestions سؤال متاح',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _headerIconButton(
            icon: Icons.emoji_events_outlined,
            tooltip: 'سجل النتائج',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RecordsScreen(repo: widget.repo)),
            ),
          ),
          const SizedBox(width: 6),
          _headerIconButton(
            icon: Icons.edit_note_rounded,
            tooltip: 'بنك الأسئلة',
            filled: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => QuestionBankScreen(repo: widget.repo)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppColors.primaryLight : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: filled ? AppColors.primary.withValues(alpha: 0.25) : AppColors.border,
              ),
            ),
            child: Icon(
              icon,
              color: filled ? AppColors.primary : AppColors.textSecondary,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildModeSelector() {
    return Row(
      children: [
        Expanded(
          child: _modeCard(
            selected: _mode == QuizMode.solo,
            icon: Icons.timer_rounded,
            title: 'لاعب واحد',
            subtitle: 'ضد الزمن • عداد فوري',
            accent: AppColors.primary,
            onTap: () => setState(() => _mode = QuizMode.solo),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _modeCard(
            selected: _mode == QuizMode.versus,
            icon: Icons.groups_rounded,
            title: 'مسابقة شخصين',
            subtitle: 'تنافس على نفس الجهاز',
            accent: AppColors.player2,
            onTap: () => setState(() => _mode = QuizMode.versus),
          ),
        ),
      ],
    );
  }

  Widget _modeCard({
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? accent : AppColors.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: selected ? accent : AppColors.background,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    icon,
                    color: selected ? Colors.white : AppColors.textSecondary,
                    size: 20,
                  ),
                ),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: accent, size: 20),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: selected ? accent : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersusOptions() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _p1Controller,
                  decoration: const InputDecoration(
                    labelText: 'اللاعب الأول',
                    prefixIcon: Icon(Icons.person_rounded, color: AppColors.player1, size: 20),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _p2Controller,
                  decoration: const InputDecoration(
                    labelText: 'اللاعب الثاني',
                    prefixIcon: Icon(Icons.person_rounded, color: AppColors.player2, size: 20),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _pillButton(
                  label: 'سؤال بسؤال (تناوب)',
                  selected: _versusStyle == VersusStyle.turnByTurn,
                  color: AppColors.primary,
                  onTap: () => setState(() => _versusStyle = VersusStyle.turnByTurn),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _pillButton(
                  label: 'جولتان (نفس الأسئلة)',
                  selected: _versusStyle == VersusStyle.sameQuestions,
                  color: AppColors.primary,
                  onTap: () => setState(() => _versusStyle = VersusStyle.sameQuestions),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSourceSelector(int totalQuestions) {
    return Row(
      children: [
        Expanded(
          child: _sourceTab(
            selected: _isRandomAll,
            icon: Icons.shuffle_rounded,
            label: 'عشوائي (الكل)',
            badge: '$totalQuestions',
            onTap: () => setState(() => _isRandomAll = true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _sourceTab(
            selected: !_isRandomAll,
            icon: Icons.topic_rounded,
            label: 'اختيار موضوع',
            badge: '${widget.repo.allTopics.length}',
            onTap: () => setState(() {
              _isRandomAll = false;
              if (_selectedTopicId == null && widget.repo.allTopics.isNotEmpty) {
                _selectedTopicId = widget.repo.allTopics.first.id;
              }
            }),
          ),
        ),
      ],
    );
  }

  Widget _sourceTab({
    required bool selected,
    required IconData icon,
    required String label,
    required String badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: selected ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? Colors.white.withValues(alpha: 0.22) : AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopicsGrid(List<TopicItem> topics) {
    return Column(
      children: topics.map((topic) {
        final count = widget.repo.countForTopic(topic.id);
        final selected = _selectedTopicId == topic.id;
        final color = parseHexColor(topic.colorHex);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _selectedTopicId = topic.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: selected ? color.withValues(alpha: 0.08) : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? color : AppColors.border,
                  width: selected ? 1.8 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: selected ? 0.18 : 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(mapTopicIcon(topic.icon), color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${topic.grade} • $count سؤال',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: selected ? color : AppColors.border,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCountSelector() {
    final options = _mode == QuizMode.solo ? _soloCountOptions() : _versusCountOptions();
    final activeValue = _mode == QuizMode.solo ? _effectiveSoloCount : _effectiveVersusPerPlayer;
    final maxValue = _mode == QuizMode.solo ? _availableCount : _maxVersusPerPlayer;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((n) {
        final isSelected = n == activeValue && n > 0;
        final isAll = n == maxValue && maxValue > 0;
        final label = n == 0 ? 'لا توجد أسئلة' : (isAll ? 'الكل ($n)' : '$n');
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: n == 0
              ? null
              : () => setState(() {
                    if (_mode == QuizMode.solo) {
                      _soloCount = n;
                    } else {
                      _versusPerPlayerCount = n;
                    }
                  }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _pillButton({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : AppColors.background,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: selected ? color : AppColors.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildBestTimeBadge(SoloRecord best) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.amberBg.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded, color: AppColors.amber, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'أفضل نتيجة لك هنا: ${best.correctCount}/${best.questionCount} في ${formatSecondsCompact(best.totalMs)}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomStartBar(bool canStart) {
    final topicShort = _isRandomAll || _selectedTopicId == null
        ? 'عشوائي'
        : widget.repo.topicNameById(_selectedTopicId!);
    final summary = _mode == QuizMode.solo
        ? '$topicShort • ${formatQuestionCount(_effectiveSoloCount)} • مع الزمن'
        : '$topicShort • $_effectiveVersusPerPlayer لكل لاعب';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: canStart ? _startQuiz : null,
                  icon: Icon(
                    _mode == QuizMode.solo ? Icons.play_arrow_rounded : Icons.bolt_rounded,
                    size: 24,
                  ),
                  label: Text(
                    _mode == QuizMode.solo ? 'ابدأ المسابقة الآن' : 'ابدأ التحدي',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
