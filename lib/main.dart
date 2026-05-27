import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'screens/welcome_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/result_screen.dart';
import 'screens/manage_questions_screen.dart';
import 'models/question.dart';
import 'models/quiz.dart';
import 'theme/app_colors.dart';

void main() {
  runApp(const EduQuizApp());
}

class EduQuizApp extends StatefulWidget {
  const EduQuizApp({super.key});

  @override
  State<EduQuizApp> createState() => _EduQuizAppState();
}

class _EduQuizAppState extends State<EduQuizApp> {
  String screen = 'welcome';
  List<Question> questions = [];
  int finalScore = 0;
  List<Quiz> quizzes = [];
  String? selectedQuizId;

  // Paused test state variables
  String? pausedQuizId;
  List<Question>? pausedCurrentQuestions;
  List<Question>? pausedRetryQueue;
  int? pausedCurrentIdx;
  int? pausedScore;
  bool? pausedIsAnswered;
  int? pausedSelectedId;
  bool? pausedIsRetryPhase;
  int? pausedInitialTotal;

  @override
  void initState() {
    super.initState();
    _loadQuizzes();
  }

  Future<void> _loadQuizzes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final quizzesJson = prefs.getString('testix_quizzes');
      final selectedId = prefs.getString('testix_selected_id');
      
      if (quizzesJson != null) {
        final List<dynamic> decoded = jsonDecode(quizzesJson);
        setState(() {
          quizzes = decoded.map((item) => Quiz.fromJson(item as Map<String, dynamic>)).toList();
          selectedQuizId = selectedId;
          
          if (selectedQuizId == null && quizzes.isNotEmpty) {
            selectedQuizId = quizzes.first.id;
          }
        });
      }
    } catch (e) {
      debugPrint("Ошибка загрузки опросов: $e");
    }
  }

  Future<void> _saveQuizzes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final quizzesJson = jsonEncode(quizzes.map((q) => q.toJson()).toList());
      await prefs.setString('testix_quizzes', quizzesJson);
      if (selectedQuizId != null) {
        await prefs.setString('testix_selected_id', selectedQuizId!);
      } else {
        await prefs.remove('testix_selected_id');
      }
    } catch (e) {
      debugPrint("Ошибка сохранения опросов: $e");
    }
  }

  void createQuiz(String name) {
    setState(() {
      final newQuiz = Quiz(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        questions: [],
      );
      quizzes.add(newQuiz);
      selectedQuizId = newQuiz.id;
      screen = 'manage_questions';
      _saveQuizzes();
    });
  }

  void importQuiz(String name, List<Question> parsedQuestions) {
    setState(() {
      final newQuiz = Quiz(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        questions: parsedQuestions,
      );
      quizzes.add(newQuiz);
      selectedQuizId = newQuiz.id;
      _saveQuizzes();
    });
  }

  void deleteQuiz(String id) {
    setState(() {
      quizzes.removeWhere((q) => q.id == id);
      if (selectedQuizId == id) {
        if (quizzes.isNotEmpty) {
          selectedQuizId = quizzes.first.id;
        } else {
          selectedQuizId = null;
        }
      }
      // If deleted the paused quiz, clear the paused state
      if (pausedQuizId == id) {
        clearPausedQuizState();
      }
      _saveQuizzes();
    });
  }

  void selectQuiz(String id) {
    setState(() {
      selectedQuizId = id;
      _saveQuizzes();
    });
  }

  void updateSelectedQuizQuestions(List<Question> newQuestions) {
    setState(() {
      final index = quizzes.indexWhere((q) => q.id == selectedQuizId);
      if (index != -1) {
        quizzes[index] = Quiz(
          id: quizzes[index].id,
          name: quizzes[index].name,
          questions: newQuestions,
        );
      }
      _saveQuizzes();
    });
  }

  void pauseQuiz(
    List<Question> curQ,
    List<Question> retQ,
    int idx,
    int curScore,
    bool answered,
    int? selId,
    bool retryPhase,
    int initTotal,
  ) {
    setState(() {
      pausedQuizId = selectedQuizId;
      pausedCurrentQuestions = curQ;
      pausedRetryQueue = retQ;
      pausedCurrentIdx = idx;
      pausedScore = curScore;
      pausedIsAnswered = answered;
      pausedSelectedId = selId;
      pausedIsRetryPhase = retryPhase;
      pausedInitialTotal = initTotal;
      screen = 'welcome';
    });
  }

  void clearPausedQuizState() {
    pausedQuizId = null;
    pausedCurrentQuestions = null;
    pausedRetryQueue = null;
    pausedCurrentIdx = null;
    pausedScore = null;
    pausedIsAnswered = null;
    pausedSelectedId = null;
    pausedIsRetryPhase = null;
    pausedInitialTotal = null;
  }

  void resumeQuiz() {
    setState(() {
      screen = 'quiz';
    });
  }

  void startQuiz() {
    setState(() {
      clearPausedQuizState(); // Clear any paused state for a fresh start!
      final selectedQuiz = quizzes.firstWhere(
        (q) => q.id == selectedQuizId,
        orElse: () => Quiz(id: '', name: '', questions: []),
      );

      if (selectedQuiz.questions.isEmpty) return;

      // Create deep copies of questions to avoid modifying the original database
      questions = selectedQuiz.questions.map((q) => Question(
        id: q.id,
        text: q.text,
        options: List.from(q.options.map((o) => Option(text: o.text, isCorrect: o.isCorrect))),
      )).toList()..shuffle();

      // Shuffle options for each question independently
      for (var q in questions) {
        q.options.shuffle();
      }
      screen = 'quiz';
    });
  }

  void finishQuiz(int score) {
    setState(() {
      clearPausedQuizState(); // Finished so clean up!
      finalScore = score;
      screen = 'result';
    });
  }

  void restart() {
    setState(() {
      screen = 'welcome';
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Testix',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryBlue,
          brightness: Brightness.light,
          surface: AppColors.softGrey,
          onSurface: AppColors.textMain,
          primary: AppColors.primaryBlue,
          onPrimary: AppColors.white,
        ),
        cardTheme: const CardThemeData(
          color: AppColors.white,
          surfaceTintColor: Colors.transparent,
        ),
        fontFamily: 'Inter',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryLight,
          brightness: Brightness.dark,
          surface: AppColors.bgDark,
          onSurface: AppColors.textMainDark,
          primary: AppColors.primaryLight,
          onPrimary: AppColors.primaryDark,
        ),
        cardTheme: const CardThemeData(
          color: AppColors.cardDark,
          surfaceTintColor: Colors.transparent,
        ),
        fontFamily: 'Inter',
      ),
      home: _buildCurrentScreen(),
    );
  }

  Widget _buildCurrentScreen() {
    switch (screen) {
      case 'quiz':
        final selectedQuiz = quizzes.firstWhere(
          (q) => q.id == selectedQuizId,
          orElse: () => Quiz(id: '', name: '', questions: []),
        );
        return QuizScreen(
          questions: selectedQuiz.questions, 
          onFinish: finishQuiz,
          onBackPressed: pauseQuiz,
          // Pass the paused state parameters
          initialCurrentQuestions: pausedCurrentQuestions,
          initialRetryQueue: pausedRetryQueue,
          initialCurrentIdx: pausedCurrentIdx,
          initialScore: pausedScore,
          initialIsAnswered: pausedIsAnswered,
          initialSelectedId: pausedSelectedId,
          initialIsRetryPhase: pausedIsRetryPhase,
          initialTotalQuestions: pausedInitialTotal,
        );
      case 'result':
        return ResultScreen(
          score: finalScore,
          total: questions.length,
          onRestart: restart,
        );
      case 'manage_questions':
        final selectedQuiz = quizzes.firstWhere(
          (q) => q.id == selectedQuizId,
          orElse: () => Quiz(id: '', name: '', questions: []),
        );
        return ManageQuestionsScreen(
          customQuestions: selectedQuiz.questions,
          useCustomDataset: true,
          onUpdateDataset: (newQuestions, _) {
            updateSelectedQuizQuestions(newQuestions);
          },
          onImportNewQuiz: importQuiz,
          onBackPressed: () {
            setState(() {
              screen = 'welcome';
            });
          },
        );
      default:
        return WelcomeScreen(
          quizzes: quizzes,
          selectedQuizId: selectedQuizId,
          onSelectQuiz: selectQuiz,
          onDeleteQuiz: deleteQuiz,
          onCreateQuiz: createQuiz,
          onImportQuiz: importQuiz,
          onStart: startQuiz,
          onResume: resumeQuiz,
          hasPausedTest: selectedQuizId != null && selectedQuizId == pausedQuizId,
          onManageQuestions: () {
            setState(() {
              screen = 'manage_questions';
            });
          },
        );
    }
  }
}
