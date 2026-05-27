import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/question.dart';
import '../theme/app_colors.dart';

class QuizScreen extends StatefulWidget {
  final List<Question> questions;
  final Function(int) onFinish;

  // State variables for resuming a paused test
  final List<Question>? initialCurrentQuestions;
  final List<Question>? initialRetryQueue;
  final int? initialCurrentIdx;
  final int? initialScore;
  final bool? initialIsAnswered;
  final int? initialSelectedId;
  final bool? initialIsRetryPhase;
  final int? initialTotalQuestions;
  
  // Callback when user wants to pause and return to main menu
  final Function(
    List<Question> currentQuestions,
    List<Question> retryQueue,
    int currentIdx,
    int score,
    bool isAnswered,
    int? selectedId,
    bool isRetryPhase,
    int initialTotal,
  ) onBackPressed;

  const QuizScreen({
    super.key,
    required this.questions,
    required this.onFinish,
    required this.onBackPressed,
    this.initialCurrentQuestions,
    this.initialRetryQueue,
    this.initialCurrentIdx,
    this.initialScore,
    this.initialIsAnswered,
    this.initialSelectedId,
    this.initialIsRetryPhase,
    this.initialTotalQuestions,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late List<Question> currentQuestions;
  List<Question> retryQueue = [];
  int currentIdx = 0;
  int score = 0;
  bool isAnswered = false;
  int? selectedId;
  bool isRetryPhase = false;
  late int initialTotal;

  @override
  void initState() {
    super.initState();
    currentQuestions = widget.initialCurrentQuestions ?? List.from(widget.questions);
    retryQueue = widget.initialRetryQueue ?? [];
    currentIdx = widget.initialCurrentIdx ?? 0;
    score = widget.initialScore ?? 0;
    isAnswered = widget.initialIsAnswered ?? false;
    selectedId = widget.initialSelectedId;
    isRetryPhase = widget.initialIsRetryPhase ?? false;
    initialTotal = widget.initialTotalQuestions ?? widget.questions.length;
  }

  void handleAnswer(int index) {
    if (isAnswered) return;

    final question = currentQuestions[currentIdx];
    final isCorrect = question.options[index].isCorrect;

    setState(() {
      isAnswered = true;
      selectedId = index;
      
      if (isCorrect) {
        if (!isRetryPhase) {
          score++;
        }
        HapticFeedback.lightImpact();
      } else {
        if (!retryQueue.contains(question)) {
          retryQueue.add(question);
        }
        HapticFeedback.heavyImpact();
      }
    });

    final capturedIdx = currentIdx;
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && isAnswered && currentIdx == capturedIdx) {
        _goToNextQuestion();
      }
    });
  }

  void _goToNextQuestion() {
    if (!isAnswered) return;

    if (currentIdx < currentQuestions.length - 1) {
      setState(() {
        currentIdx++;
        isAnswered = false;
        selectedId = null;
      });
    } else {
      if (retryQueue.isNotEmpty) {
        setState(() {
          isRetryPhase = true;
          currentQuestions = List.from(retryQueue);
          retryQueue.clear();
          currentIdx = 0;
          isAnswered = false;
          selectedId = null;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Давайте разберем вопросы, в которых вы ошиблись!"),
            backgroundColor: AppColors.primaryBlue,
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        widget.onFinish(score);
      }
    }
  }

  Color getButtonColor(int index, ColorScheme colorScheme) {
    if (!isAnswered) return colorScheme.surface;
    final option = currentQuestions[currentIdx].options[index];

    if (option.isCorrect) return AppColors.accentGreen;
    if (selectedId == index && !option.isCorrect) return AppColors.accentRed;

    return colorScheme.surface;
  }

  Color getTextColor(int index, ColorScheme colorScheme) {
    if (!isAnswered) return colorScheme.onSurface;
    final option = currentQuestions[currentIdx].options[index];

    if (option.isCorrect || selectedId == index) return Colors.white;
    return colorScheme.onSurface;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final question = currentQuestions[currentIdx];
    final double progress = isRetryPhase 
      ? (currentIdx + 1) / currentQuestions.length
      : (currentIdx + 1) / initialTotal;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: "Выйти в меню (прогресс сохранится)",
          onPressed: () {
            HapticFeedback.lightImpact();
            widget.onBackPressed(
              currentQuestions,
              retryQueue,
              currentIdx,
              score,
              isAnswered,
              selectedId,
              isRetryPhase,
              initialTotal,
            );
          },
        ),
        title: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRetryPhase 
                    ? "Повторение: ${currentIdx + 1} из ${currentQuestions.length}"
                    : "Вопрос ${currentIdx + 1} из $initialTotal",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: isRetryPhase ? AppColors.accentRed : colorScheme.primary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    "Счет: $score",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: AppColors.border.withOpacity(0.2),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isRetryPhase ? AppColors.accentRed : colorScheme.primary
                ),
                minHeight: 8,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    question.text,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 30),
                  ...List.generate(question.options.length, (index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () => handleAnswer(index),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: getButtonColor(index, colorScheme),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isAnswered && (question.options[index].isCorrect || selectedId == index)
                                  ? getButtonColor(index, colorScheme)
                                  : AppColors.border.withOpacity(0.3),
                              width: 2,
                            ),
                          ),
                          child: Text(
                            question.options[index].text,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: getTextColor(index, colorScheme),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  if (isAnswered) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _goToNextQuestion,
                        icon: Icon(Icons.arrow_forward, color: colorScheme.onPrimary),
                        label: Text(
                          currentIdx < currentQuestions.length - 1 
                            ? "Следующий вопрос" 
                            : (retryQueue.isNotEmpty ? "Завершить и разобрать ошибки" : "Посмотреть результаты"),
                          style: TextStyle(color: colorScheme.onPrimary, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        "Автопереход через 3 секунды...",
                        style: TextStyle(
                          fontSize: 12, 
                          color: isDarkMode ? AppColors.textMutedDark : AppColors.textMuted, 
                          fontStyle: FontStyle.italic
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
