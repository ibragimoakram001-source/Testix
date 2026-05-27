import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import '../models/quiz.dart';
import '../models/question.dart';
import '../theme/app_colors.dart';
import '../utils/question_parser.dart';

class WelcomeScreen extends StatefulWidget {
  final List<Quiz> quizzes;
  final String? selectedQuizId;
  final Function(String id) onSelectQuiz;
  final Function(String id) onDeleteQuiz;
  final Function(String name) onCreateQuiz;
  final Function(String name, List<Question> questions) onImportQuiz;
  final VoidCallback onStart;
  final VoidCallback onResume;
  final bool hasPausedTest;
  final VoidCallback onManageQuestions;

  const WelcomeScreen({
    super.key,
    required this.quizzes,
    required this.selectedQuizId,
    required this.onSelectQuiz,
    required this.onDeleteQuiz,
    required this.onCreateQuiz,
    required this.onImportQuiz,
    required this.onStart,
    required this.onResume,
    required this.hasPausedTest,
    required this.onManageQuestions,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _isImporting = false;

  void _showImportInstructionsDialog(BuildContext context) {
    HapticFeedback.lightImpact();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.info_outline, color: Theme.of(context).colorScheme.primary, size: 28),
            const SizedBox(width: 10),
            const Text(
              "Инструкция по импорту",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Testix поддерживает автоматический импорт тестов из файлов.",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _buildSectionTitle("📁 1. Поддерживаемые форматы"),
              const Text(
                "• DOCX, DOC (Документы Word)\n• PDF (Текстовые PDF-файлы)\n• TXT (Простые текстовые файлы в кодировке UTF-8)",
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              _buildSectionTitle("❓ 2. Как оформлять вопросы"),
              const Text(
                "Вопрос может заканчиваться знаком вопроса ? или переходом на новую строку (клавиша Enter) после текста вопроса.\n\n"
                "Пример 1 (с ?):\n"
                "Столица Франции?\n\n"
                "Пример 2 (без ?):\n"
                "Столица Франции - это ........",
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              _buildSectionTitle("🎯 3. Как помечать правильный ответ"),
              const Text(
                "Добавьте знак решётки # в начало или в конец правильного варианта ответа.\n\n"
                "Например:\n"
                "• #Париж (знак в начале)\n"
                "• Париж# (знак в конце)",
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              _buildSectionTitle("📝 4. Полный пример файла"),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.white10 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDarkMode ? Colors.white24 : Colors.grey.shade300),
                ),
                child: const Text(
                  "Столица Франции?\n"
                  "#Париж\n"
                  "Лондон\n"
                  "Рим\n\n"
                  "Столица Германии - это ........\n"
                  "Мюнхен\n"
                  "Берлин#\n"
                  "Гамбург",
                  style: TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Понятно", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  void _showCreateQuizDialog(BuildContext context) {
    final controller = TextEditingController();
    HapticFeedback.lightImpact();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          "Создать новый опрос",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: "Название опроса",
            hintText: "Например: Тест по физике",
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Отмена"),
          ),
          ElevatedButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                Navigator.pop(ctx);
                widget.onCreateQuiz(name);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text("Создать"),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndParseFile() async {
    setState(() {
      _isImporting = true;
    });
    
    try {
      HapticFeedback.mediumImpact();
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['docx', 'pdf', 'doc', 'txt'],
        withData: true,
      );

      if (result == null) {
        setState(() {
          _isImporting = false;
        });
        return;
      }

      final file = result.files.single;
      Uint8List? bytes = file.bytes;
      
      if (bytes == null && file.path != null) {
        final f = File(file.path!);
        bytes = await f.readAsBytes();
      }

      if (bytes == null) {
        throw Exception("Не удалось прочитать содержимое файла.");
      }

      final parsed = await QuestionParser.parseFile(file.name, bytes);
      final quizName = file.name.split('.').first;
      
      if (mounted) {
        widget.onImportQuiz(quizName, parsed);
        HapticFeedback.mediumImpact();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Опрос \"$quizName\" успешно добавлен (${parsed.length} вопр.)!"),
            backgroundColor: AppColors.accentGreen,
          ),
        );
      }
    } catch (e) {
      HapticFeedback.vibrate();
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.error, color: AppColors.accentRed),
                SizedBox(width: 8),
                Text("Ошибка импорта"),
              ],
            ),
            content: Text(e.toString().replaceAll("Exception: ", "")),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("ОК"),
              )
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
      }
    }
  }

  void _confirmDeleteQuiz(BuildContext context, String id, String name) {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Удалить опрос?"),
        content: Text("Вы действительно хотите удалить опрос \"$name\"? Это действие нельзя отменить."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Отмена"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onDeleteQuiz(id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Опрос \"$name\" удален.")),
              );
            },
            child: const Text("Удалить", style: TextStyle(color: AppColors.accentRed)),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandLogo(ColorScheme colorScheme) {
    return Container(
      width: 90,
      height: 90,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cybertech detail
          Positioned(
            top: 14,
            right: 14,
            child: Icon(
              Icons.blur_on,
              size: 24,
              color: Colors.white.withOpacity(0.15),
            ),
          ),
          // Stacked check and arrow from the Testix logo
          Transform.translate(
            offset: const Offset(-3, 3),
            child: const Icon(
              Icons.check_rounded,
              size: 48,
              color: AppColors.accentGreen,
            ),
          ),
          Transform.translate(
            offset: const Offset(10, -10),
            child: const Icon(
              Icons.arrow_outward_rounded,
              size: 38,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final hasQuizzes = widget.quizzes.isNotEmpty;
    
    final selectedQuiz = widget.quizzes.firstWhere(
      (q) => q.id == widget.selectedQuizId,
      orElse: () => Quiz(id: '', name: '', questions: []),
    );
    final hasQuestions = selectedQuiz.id.isNotEmpty && selectedQuiz.questions.isNotEmpty;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Card(
              elevation: 12,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Premium Custom Brand Logo mimicking the icon
                    _buildBrandLogo(colorScheme),
                    const SizedBox(height: 20),
                    Text(
                      "Testix",
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        color: colorScheme.primary,
                        letterSpacing: -1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Интеллектуальная система тестирования знаний",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13, 
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? AppColors.textMutedDark : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 28),
                    
                    // Main Content: Quizzes List or Empty State Card
                    if (!hasQuizzes)
                      _buildEmptyStateCard(colorScheme)
                    else
                      _buildQuizzesOverview(colorScheme),
                    
                    const SizedBox(height: 28),
                    
                    // Action Buttons (Play / Resume / Restart)
                    if (hasQuestions) ...[
                      if (widget.hasPausedTest) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: widget.onResume,
                            icon: const Icon(Icons.play_circle_fill, size: 24, color: Colors.white),
                            label: Text(
                              "Продолжить тест: ${selectedQuiz.name}",
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: widget.onStart,
                            icon: const Icon(Icons.refresh, size: 20),
                            label: const Text(
                              "Начать заново",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.primary,
                              side: BorderSide(color: colorScheme.primary, width: 2),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ] else ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: widget.onStart,
                            icon: const Icon(Icons.play_arrow, size: 24, color: Colors.white),
                            label: Text(
                              "Начать тест: ${selectedQuiz.name}",
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 4,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],

                    // Action buttons row for creation / import
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _showCreateQuizDialog(context),
                            icon: const Icon(Icons.add, size: 20, color: Colors.white),
                            label: const Text(
                              "Создать опрос",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isImporting ? null : _pickAndParseFile,
                            icon: _isImporting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.upload_file, size: 20),
                            label: const Text(
                              "Импорт файла",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.primary,
                              side: BorderSide(color: colorScheme.primary, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard(ColorScheme colorScheme) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.primary.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.white10 : AppColors.border.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.library_books_outlined,
            size: 48,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          const Text(
            "Нет созданных опросов",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Вы еще не добавили ни одного опроса.\nСоздайте новый опрос вручную или импортируйте готовый файл (DOCX, PDF, TXT)!",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => _showImportInstructionsDialog(context),
            icon: const Icon(Icons.info_outline, size: 16),
            label: const Text("Инструкция по импорту"),
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.primary,
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuizzesOverview(ColorScheme colorScheme) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.primary.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.primary.withOpacity(0.15),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    "Ваши опросы",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                ),
              ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.help_outline, size: 18, color: colorScheme.primary.withOpacity(0.8)),
                    onPressed: () => _showImportInstructionsDialog(context),
                    tooltip: "Инструкция по импорту",
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "${widget.quizzes.length}",
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.quizzes.length,
              itemBuilder: (context, index) {
                final quiz = widget.quizzes[index];
                final isSelected = quiz.id == widget.selectedQuizId;
                
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  child: InkWell(
                    onTap: () => widget.onSelectQuiz(quiz.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 10.0),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? colorScheme.primary.withOpacity(0.08) 
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected 
                              ? colorScheme.primary.withOpacity(0.3) 
                              : Colors.transparent,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.assignment_outlined,
                            color: isSelected ? colorScheme.primary : Colors.grey,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  quiz.name,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    color: isSelected 
                                        ? colorScheme.primary 
                                        : (isDarkMode ? Colors.white : AppColors.textMain),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "${quiz.questions.length} вопр.",
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isSelected 
                                        ? colorScheme.primary.withOpacity(0.7) 
                                        : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          
                          IconButton(
                            icon: const Icon(Icons.edit_note_outlined, size: 20),
                            onPressed: () {
                              widget.onSelectQuiz(quiz.id);
                              Future.microtask(() => widget.onManageQuestions());
                            },
                            tooltip: "Редактировать вопросы",
                            color: isSelected ? colorScheme.primary : Colors.grey.shade600,
                          ),
                          
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            onPressed: () => _confirmDeleteQuiz(context, quiz.id, quiz.name),
                            tooltip: "Удалить опрос",
                            color: AppColors.accentRed.withOpacity(0.8),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
