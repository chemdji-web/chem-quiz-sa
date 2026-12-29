import 'package:material_ui/material_ui.dart';

const List<String> arabicOptionLabels = ['أ', 'ب', 'ج', 'د'];

String formatStopwatch(int ms) {
  final safeMs = ms < 0 ? 0 : ms;
  final totalSeconds = safeMs ~/ 1000;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  final tenths = (safeMs % 1000) ~/ 100;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  return '$mm:$ss.$tenths';
}

String formatSecondsCompact(int ms) {
  final seconds = (ms < 0 ? 0 : ms) / 1000.0;
  if (seconds >= 60) {
    final m = (seconds / 60).floor();
    final s = seconds - (m * 60);
    return '$m د ${s.toStringAsFixed(1)} ث';
  }
  return '${seconds.toStringAsFixed(1)} ث';
}

String formatArabicDate(int timestampMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year;
  return '$year/$month/$day';
}

String formatQuestionCount(int count) {
  if (count == 1) return 'سؤال واحد';
  if (count == 2) return 'سؤالان';
  if (count >= 3 && count <= 10) return '$count أسئلة';
  return '$count سؤالاً';
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFF0F766E)}) {
  var cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    cleaned = 'FF$cleaned';
  }
  final value = int.tryParse(cleaned, radix: 16);
  if (value == null) return fallback;
  return Color(value);
}

IconData mapTopicIcon(String name) {
  switch (name) {
    case 'science':
      return Icons.science_rounded;
    case 'bubble_chart':
      return Icons.bubble_chart_rounded;
    case 'hub':
      return Icons.hub_rounded;
    case 'speed':
      return Icons.speed_rounded;
    case 'local_fire_department':
      return Icons.local_fire_department_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    case 'hexagon':
      return Icons.hexagon_rounded;
    case 'auto_awesome':
      return Icons.auto_awesome_rounded;
    default:
      return Icons.menu_book_rounded;
  }
}

final RegExp _arabicCharsRegex = RegExp(r'[\u0600-\u06FF]');

/// Returns LTR for pure chemical formulas/equations/numbers (no Arabic letters)
/// so expressions like `ΔH < 0`, `Al₂O₃`, `1s² 2s² 2p⁴`, or `−log[H⁺]` never flip.
TextDirection smartTextDirection(String text) {
  return _arabicCharsRegex.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
}

