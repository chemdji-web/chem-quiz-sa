import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/question_repository.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChemQuizApp());
}

class ChemQuizApp extends StatefulWidget {
  const ChemQuizApp({super.key});

  @override
  State<ChemQuizApp> createState() => _ChemQuizAppState();
}

class _ChemQuizAppState extends State<ChemQuizApp> {
  final QuestionRepository _repo = QuestionRepository();
  late final Future<void> _initFuture;

  @override
  void initState() {
    super.initState();
    _initFuture = _repo.init();
  }

  @override
  void dispose() {
    _repo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مسابقة الكيمياء',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: FutureBuilder<void>(
        future: _initFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 84,
                        height: 84,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'مسابقة الكيمياء',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'تعذّر تحميل بنك الأسئلة: ${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          return HomeScreen(repo: _repo);
        },
      ),
    );
  }
}
