import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/question_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class QuestionBankScreen extends StatefulWidget {
  final QuestionRepository repo;

  const QuestionBankScreen({super.key, required this.repo});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  String? _filterTopicId; // null = all
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_refresh);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  List<QuizQuestion> get _filteredQuestions {
    final q = _searchQuery.trim().toLowerCase();
    return widget.repo.questionsForTopic(_filterTopicId).where((item) {
      if (q.isEmpty) return true;
      return item.question.toLowerCase().contains(q) ||
          item.options.any((o) => o.toLowerCase().contains(q)) ||
          item.explanation.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openAddEditSheet({QuizQuestion? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _QuestionEditorSheet(
        repo: widget.repo,
        existing: existing,
        initialTopicId: _filterTopicId,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'تمت إضافة السؤال بنجاح!' : 'تم حفظ التعديلات بنجاح!'),
        ),
      );
    }
  }

  Future<void> _openImportSheet() async {
    final imported = await showModalBottomSheet<ImportResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _BulkImportSheet(repo: widget.repo),
    );
    if (imported != null && mounted) {
      final msg = StringBuffer('تمت إضافة ${imported.addedQuestions} سؤالاً');
      if (imported.addedTopics > 0) {
        msg.write(' و${imported.addedTopics} موضوع جديد');
      }
      if (imported.errors.isNotEmpty) {
        msg.write(' (تجاهل ${imported.errors.length} ملاحظة)');
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _openAddTopicDialog() async {
    final nameCtrl = TextEditingController();
    final gradeCtrl = TextEditingController(text: 'إضافي');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة موضوع جديد', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'اسم الموضوع',
                hintText: 'مثال: الكيمياء النووية',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: gradeCtrl,
              decoration: const InputDecoration(
                labelText: 'المقرر / الصف (اختياري)',
                hintText: 'مثال: كيمياء 3',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final topic = await widget.repo.addTopic(name: nameCtrl.text, grade: gradeCtrl.text);
      setState(() => _filterTopicId = topic.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة الموضوع "${topic.name}"')),
        );
      }
    }
  }

  Future<void> _exportBank() async {
    final jsonStr = widget.repo.exportJson(customOnly: false);
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم نسخ كامل بنك الأسئلة (${widget.repo.allQuestions.length} سؤال) بصيغة JSON إلى الحافظة.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة ضبط بنك الأسئلة؟', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'سيتم حذف الأسئلة والمواضيع المضافة واستعادة البنك الافتراضي للمناهج السعودية.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.wrong),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إعادة ضبط'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.repo.resetBankToDefault();
      if (mounted) {
        setState(() => _filterTopicId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت استعادة البنك الافتراضي بنجاح.')),
        );
      }
    }
  }

  Future<void> _confirmDelete(QuizQuestion q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف السؤال؟', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(q.question, maxLines: 3, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.wrong),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.repo.deleteQuestion(q.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredQuestions;
    final topics = widget.repo.allTopics;

    return Scaffold(
      appBar: AppBar(
        title: Text('بنك الأسئلة (${widget.repo.allQuestions.length})'),
        actions: [
          IconButton(
            tooltip: 'استيراد مجموعة (JSON / CSV)',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: _openImportSheet,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'topic') _openAddTopicDialog();
              if (v == 'import') _openImportSheet();
              if (v == 'export') _exportBank();
              if (v == 'reset') _confirmReset();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'topic',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.create_new_folder_rounded),
                  title: Text('إضافة موضوع جديد'),
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.upload_file_rounded),
                  title: Text('استيراد مجموعة (JSON / CSV)'),
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.copy_all_rounded),
                  title: Text('نسخ البنك كاملاً (JSON)'),
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'reset',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.restart_alt_rounded, color: AppColors.wrong),
                  title: Text('استعادة البنك الافتراضي', style: TextStyle(color: AppColors.wrong)),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openAddEditSheet(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('إضافة سؤال', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث في الأسئلة أو الخيارات...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _topicChip(
                      label: 'الكل (${widget.repo.allQuestions.length})',
                      selected: _filterTopicId == null,
                      onTap: () => setState(() => _filterTopicId = null),
                    ),
                    const SizedBox(width: 8),
                    ...topics.map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _topicChip(
                          label: '${t.name} (${widget.repo.countForTopic(t.id)})',
                          selected: _filterTopicId == t.id,
                          onTap: () => setState(() => _filterTopicId = t.id),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Quick action banner showing how easy bulk adding is
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                        ),
                        onPressed: _openImportSheet,
                        icon: const Icon(Icons.playlist_add_rounded, size: 19),
                        label: const Text('استيراد مجموعة (JSON / CSV)', style: TextStyle(fontSize: 13)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                      ),
                      onPressed: _openAddTopicDialog,
                      icon: const Icon(Icons.add_box_outlined, size: 19),
                      label: const Text('موضوع', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد أسئلة مطابقة لبحثك.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _buildQuestionCard(items[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topicChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionCard(QuizQuestion q) {
    final topic = widget.repo.topicById(q.topicId);
    final topicColor = topic != null ? parseHexColor(topic.colorHex) : AppColors.primary;
    final correctText = q.options.isNotEmpty ? q.options[q.correctIndex.clamp(0, q.options.length - 1)] : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: topicColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  topic?.name ?? 'عام',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: topicColor),
                ),
              ),
              if (q.isCustom) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.amberBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'مضاف',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                  ),
                ),
              ],
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 19, color: AppColors.textSecondary),
                tooltip: 'تعديل',
                onPressed: () => _openAddEditSheet(existing: q),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.wrong),
                tooltip: 'حذف',
                onPressed: () => _confirmDelete(q),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            q.question,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.45),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.correct, size: 16),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  correctText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.correct,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuestionEditorSheet extends StatefulWidget {
  final QuestionRepository repo;
  final QuizQuestion? existing;
  final String? initialTopicId;

  const _QuestionEditorSheet({
    required this.repo,
    this.existing,
    this.initialTopicId,
  });

  @override
  State<_QuestionEditorSheet> createState() => _QuestionEditorSheetState();
}

class _QuestionEditorSheetState extends State<_QuestionEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _topicId;
  late final TextEditingController _questionCtrl;
  late final TextEditingController _gradeCtrl;
  late final TextEditingController _explanationCtrl;
  late final List<TextEditingController> _optCtrls;
  int _correctIndex = 0;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final topics = widget.repo.allTopics;
    _topicId = e?.topicId ?? widget.initialTopicId ?? (topics.isNotEmpty ? topics.first.id : '');
    _questionCtrl = TextEditingController(text: e?.question ?? '');
    _gradeCtrl = TextEditingController(text: e?.grade ?? '');
    _explanationCtrl = TextEditingController(text: e?.explanation ?? '');
    _optCtrls = List.generate(
      4,
      (i) => TextEditingController(text: (e != null && i < e.options.length) ? e.options[i] : ''),
    );
    _correctIndex = e?.correctIndex ?? 0;
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    _gradeCtrl.dispose();
    _explanationCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final opts = _optCtrls.map((c) => c.text.trim()).toList();
    if (widget.existing == null) {
      await widget.repo.addQuestion(
        topicId: _topicId,
        question: _questionCtrl.text,
        options: opts,
        correctIndex: _correctIndex,
        grade: _gradeCtrl.text,
        explanation: _explanationCtrl.text,
      );
    } else {
      await widget.repo.updateQuestion(
        widget.existing!.copyWith(
          topicId: _topicId,
          question: _questionCtrl.text.trim(),
          options: opts,
          correctIndex: _correctIndex,
          grade: _gradeCtrl.text.trim(),
          explanation: _explanationCtrl.text.trim(),
        ),
      );
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final topics = widget.repo.allTopics;

    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 18),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.existing == null ? 'إضافة سؤال جديد' : 'تعديل السؤال',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: topics.any((t) => t.id == _topicId) ? _topicId : topics.first.id,
                decoration: const InputDecoration(labelText: 'الموضوع'),
                items: topics
                    .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _topicId = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _questionCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'نص السؤال *',
                  hintText: 'اكتب سؤال الكيمياء هنا...',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى كتابة نص السؤال' : null,
              ),
              const SizedBox(height: 12),
              const Text(
                'الخيارات الأربعة (اضغط على الحرف لتحديد الإجابة الصحيحة):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              ...List.generate(4, (i) {
                final isCorrect = _correctIndex == i;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _correctIndex = i),
                        child: Container(
                          width: 40,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCorrect ? AppColors.correct : AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isCorrect ? AppColors.correct : AppColors.border,
                            ),
                          ),
                          child: isCorrect
                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                              : Text(
                                  arabicOptionLabels[i],
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _optCtrls[i],
                          decoration: InputDecoration(
                            hintText: 'الخيار ${arabicOptionLabels[i]}${isCorrect ? " (الصحيح)" : ""}',
                            isDense: true,
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'أدخل الخيار ${arabicOptionLabels[i]}' : null,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _explanationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'شرح الإجابة (اختياري)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _gradeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'المقرر',
                        hintText: 'كيمياء 1',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'ملاحظة: تُرتّب الخيارات عشوائياً تلقائياً أثناء كل مسابقة.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(widget.existing == null ? 'حفظ السؤال في البنك' : 'حفظ التعديلات'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulkImportSheet extends StatefulWidget {
  final QuestionRepository repo;

  const _BulkImportSheet({required this.repo});

  @override
  State<_BulkImportSheet> createState() => _BulkImportSheetState();
}

class _BulkImportSheetState extends State<_BulkImportSheet> {
  bool _isCsv = false;
  final _inputCtrl = TextEditingController();
  String? _errorText;
  bool _busy = false;

  static const _sampleJson = '''[
  {
    "topic": "المادة وتغيراتها",
    "grade": "كيمياء 1",
    "question": "ما الرمز الكيميائي لعنصر الذهب؟",
    "options": ["Au", "Ag", "Fe", "Cu"],
    "correctIndex": 0,
    "explanation": "الرمز Au مأخوذ من الاسم اللاتيني Aurum."
  }
]''';

  static const _sampleCsv = '''الموضوع,السؤال,الخيار1,الخيار2,الخيار3,الخيار4,رقم_الإجابة(1-4),الشرح
الذرة والجدول الدوري,ما الرمز الكيميائي لعنصر البوتاسيوم؟,K,P,Po,Pt,1,رمزه K من الكلمة اللاتينية Kalium''';

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _doImport() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _errorText = 'يرجى لصق الأسئلة أولاً أو الضغط على "إدراج مثال جاهز".');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final res = _isCsv
        ? await widget.repo.importFromCsv(text)
        : await widget.repo.importFromJson(text);
    setState(() => _busy = false);

    if (res.addedQuestions == 0 && res.errors.isNotEmpty) {
      setState(() => _errorText = res.errors.take(4).join('\n'));
      return;
    }
    if (mounted) Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset + 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'استيراد مجموعة أسئلة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Text(
              'أضف عشرات الأسئلة دفعة واحدة بلصق نص JSON أو CSV. تُنشأ المواضيع الجديدة تلقائياً!',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('صيغة JSON')),
                    selected: !_isCsv,
                    onSelected: (_) => setState(() {
                      _isCsv = false;
                      _errorText = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('صيغة CSV (إكسل)')),
                    selected: _isCsv,
                    onSelected: (_) => setState(() {
                      _isCsv = true;
                      _errorText = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() {
                    _inputCtrl.text = _isCsv ? _sampleCsv : _sampleJson;
                    _errorText = null;
                  }),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                  label: const Text('إدراج مثال جاهز'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      setState(() {
                        _inputCtrl.text = data!.text!;
                        _errorText = null;
                      });
                    }
                  },
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('لصق من الحافظة'),
                ),
              ],
            ),
            Directionality(
              textDirection: _isCsv ? TextDirection.rtl : TextDirection.ltr,
              child: TextField(
                controller: _inputCtrl,
                maxLines: 8,
                style: const TextStyle(fontSize: 13, height: 1.4),
                decoration: InputDecoration(
                  hintText: _isCsv ? _sampleCsv : _sampleJson,
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.wrongBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: AppColors.wrong, fontSize: 12.5),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _busy ? null : _doImport,
                icon: const Icon(Icons.upload_rounded),
                label: Text(_busy ? 'جارٍ الاستيراد...' : 'استيراد الأسئلة الآن'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
