import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../models/question.dart';
import '../theme/app_colors.dart';
import '../utils/question_parser.dart';

class ManageQuestionsScreen extends StatefulWidget {
  final List<Question> customQuestions;
  final bool useCustomDataset;
  final Function(List<Question> newCustomQuestions, bool newUseCustom) onUpdateDataset;
  final Function(String name, List<Question> parsed) onImportNewQuiz;
  final VoidCallback onBackPressed;

  const ManageQuestionsScreen({
    super.key,
    required this.customQuestions,
    required this.useCustomDataset,
    required this.onUpdateDataset,
    required this.onImportNewQuiz,
    required this.onBackPressed,
  });

  @override
  State<ManageQuestionsScreen> createState() => _ManageQuestionsScreenState();
}

class _ManageQuestionsScreenState extends State<ManageQuestionsScreen> {
  bool _isUploading = false;
  bool _showManualForm = false;
  
  // Manual form controllers
  final _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers = List.generate(4, (_) => TextEditingController());
  int _correctOptionIdx = 0;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _questionController.dispose();
    for (var controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _copyTemplateToClipboard() {
    const template = "Какая планета ближе всего к Солнцу?\n"
        "Венера\n"
        "Меркурий#\n"
        "Марс\n"
        "Земля\n"
        "\n"
        "Столица Франции - это ........\n"
        "Лион\n"
        "Париж#\n"
        "Марсель";
    Clipboard.setData(const ClipboardData(text: template));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Шаблон скопирован в буфер обмена!"),
        backgroundColor: AppColors.accentGreen,
      ),
    );
  }

  Future<void> _pickAndParseFile() async {
    setState(() {
      _isUploading = true;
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
          _isUploading = false;
        });
        return;
      }

      final file = result.files.single;
      Uint8List? bytes = file.bytes;
      
      // Fallback if bytes are null (often on mobile/desktop platform files)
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
        widget.onImportNewQuiz(quizName, parsed);
        HapticFeedback.mediumImpact();
        
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: AppColors.accentGreen),
                SizedBox(width: 8),
                Text("Новый опрос создан!"),
              ],
            ),
            content: Text("Создан отдельный опрос \"$quizName\" (${parsed.length} вопросов) на основе импортированного файла."),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Отлично"),
              )
            ],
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
          _isUploading = false;
        });
      }
    }
  }

  void _saveManualQuestion() {
    if (!_formKey.currentState!.validate()) return;

    final questionText = _questionController.text.trim();
    List<Option> options = [];

    for (int i = 0; i < 4; i++) {
      final optText = _optionControllers[i].text.trim();
      if (optText.isNotEmpty) {
        options.add(Option(
          text: optText,
          isCorrect: i == _correctOptionIdx,
        ));
      }
    }

    if (options.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Добавьте минимум 2 варианта ответа!"),
          backgroundColor: AppColors.accentRed,
        ),
      );
      return;
    }

    final newQuestion = Question(
      id: 20000 + widget.customQuestions.length,
      text: questionText,
      options: options,
    );

    final newCustomList = List<Question>.from(widget.customQuestions)..add(newQuestion);
    widget.onUpdateDataset(newCustomList, true);

    HapticFeedback.mediumImpact();
    
    // Reset manual form
    _questionController.clear();
    for (var controller in _optionControllers) {
      controller.clear();
    }
    setState(() {
      _correctOptionIdx = 0;
      _showManualForm = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Вопрос успешно добавлен вручную!"),
        backgroundColor: AppColors.accentGreen,
      ),
    );
  }

  void _deleteQuestion(int index) {
    HapticFeedback.mediumImpact();
    final newCustomList = List<Question>.from(widget.customQuestions)..removeAt(index);
    widget.onUpdateDataset(newCustomList, newCustomList.isNotEmpty ? widget.useCustomDataset : false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Вопрос удален."),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _clearAllCustomQuestions() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Удалить все вопросы?"),
        content: const Text("Вы уверены, что хотите удалить все добавленные вручную и импортированные вопросы? Это действие нельзя отменить."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Отмена"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              HapticFeedback.heavyImpact();
              widget.onUpdateDataset([], false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Все пользовательские вопросы удалены.")),
              );
            },
            child: const Text("Удалить всё", style: TextStyle(color: AppColors.accentRed)),
          ),
        ],
      ),
    );
  }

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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    
    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBackPressed,
        ),
        title: const Text(
          "Управление вопросами",
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () => _showImportInstructionsDialog(context),
            tooltip: "Инструкция по импорту",
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dataset selection Card
            _buildDatasetSelector(colorScheme),
            const SizedBox(height: 20),

            // Import/Add options row
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.upload_file,
                    label: "Загрузить файл",
                    subtitle: "PDF, DOCX, DOC, TXT",
                    color: colorScheme.primary,
                    onTap: _isUploading ? null : _pickAndParseFile,
                    isLoading: _isUploading,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    icon: _showManualForm ? Icons.close : Icons.edit_note,
                    label: _showManualForm ? "Закрыть форму" : "Добавить вручную",
                    subtitle: _showManualForm ? "Скрыть редактор" : "Создать один вопрос",
                    color: _showManualForm ? AppColors.accentRed : AppColors.accentGreen,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _showManualForm = !_showManualForm;
                      });
                    },
                    isLoading: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Manual creation form
            if (_showManualForm) ...[
              _buildManualQuestionForm(colorScheme),
              const SizedBox(height: 20),
            ],

            // Help instruction container
            _buildInstructionsContainer(colorScheme),
            const SizedBox(height: 24),

            // Custom questions header and list
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Ваши вопросы (${widget.customQuestions.length})",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                if (widget.customQuestions.isNotEmpty)
                  TextButton.icon(
                    onPressed: _clearAllCustomQuestions,
                    icon: const Icon(Icons.delete_sweep, size: 18, color: AppColors.accentRed),
                    label: const Text("Очистить все", style: TextStyle(color: AppColors.accentRed)),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            if (widget.customQuestions.isEmpty)
              _buildEmptyStateCard(colorScheme)
            else
              _buildQuestionsList(colorScheme),
          ],
        ),
      ),
    );
  }

  Widget _buildDatasetSelector(ColorScheme colorScheme) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Выбор базы вопросов",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildSelectorTile(
                    title: "Стандартная",
                    subtitle: "100 вопросов",
                    isSelected: !widget.useCustomDataset,
                    color: colorScheme.primary,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onUpdateDataset(widget.customQuestions, false);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSelectorTile(
                    title: "Пользовательская",
                    subtitle: "${widget.customQuestions.length} вопросов",
                    isSelected: widget.useCustomDataset,
                    color: AppColors.accentGreen,
                    enabled: widget.customQuestions.isNotEmpty,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onUpdateDataset(widget.customQuestions, true);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectorTile({
    required String title,
    required String subtitle,
    required bool isSelected,
    required Color color,
    bool enabled = true,
    required VoidCallback onTap,
  }) {
    final opacity = enabled ? 1.0 : 0.5;
    return Opacity(
      opacity: opacity,
      child: InkWell(
        onTap: enabled ? onTap : () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Сначала добавьте хотя бы один вопрос!"),
              duration: Duration(seconds: 1),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.12) : Colors.transparent,
            border: Border.all(
              color: isSelected ? color : AppColors.border.withOpacity(0.3),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isSelected ? color : Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white60 : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback? onTap,
    required bool isLoading,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              if (isLoading)
                const SizedBox(
                  height: 32,
                  width: 32,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
                Icon(icon, size: 32, color: color),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white54 : AppColors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructionsContainer(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: colorScheme.primary.withOpacity(0.04),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info, color: colorScheme.primary),
                const SizedBox(width: 8),
                const Text(
                  "Инструкция по подготовке файлов",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              "Приложение автоматически распознает вопросы из документов форматов docx, pdf, txt, а также doc. Для идеального распознавания соблюдайте простые правила:",
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            _buildStepRow("1", "Вопрос автоматически определяется по знакам ?, : или точкам ... в конце строки."),
            _buildStepRow("2", "В остальных случаях разделяйте блоки вопросов пустой строкой."),
            _buildStepRow("3", "Строки после вопроса — это варианты ответов."),
            _buildStepRow("4", "Добавьте символ # в начале или в конце правильного ответа."),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? Colors.black26 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border.withOpacity(0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Пример разметки:",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                      GestureDetector(
                        onTap: _copyTemplateToClipboard,
                        child: Row(
                          children: [
                            Icon(Icons.copy, size: 14, color: colorScheme.primary),
                            const SizedBox(width: 4),
                            Text(
                              "Копировать",
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Какая планета ближе всего к Солнцу?\n"
                    "Венера\n"
                    "Меркурий#\n"
                    "Марс\n"
                    "Земля",
                    style: TextStyle(
                      fontFamily: "Courier",
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow(String step, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Text(
              step,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualQuestionForm(ColorScheme colorScheme) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.edit_note, color: AppColors.accentGreen),
                  SizedBox(width: 8),
                  Text(
                    "Создание вопроса",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _questionController,
                decoration: const InputDecoration(
                  labelText: "Текст вопроса",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.help_outline),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? "Введите текст вопроса" : null,
              ),
              const SizedBox(height: 16),
              const Text(
                "Варианты ответов (отметьте правильный):",
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...List.generate(4, (index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10.0),
                  child: Row(
                    children: [
                      Radio<int>(
                        value: index,
                        groupValue: _correctOptionIdx,
                        onChanged: (val) {
                          setState(() {
                            _correctOptionIdx = val!;
                          });
                        },
                        activeColor: AppColors.accentGreen,
                      ),
                      Expanded(
                        child: TextFormField(
                          controller: _optionControllers[index],
                          decoration: InputDecoration(
                            labelText: "Вариант ${index + 1}",
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (val) {
                            if (index < 2 && (val == null || val.trim().isEmpty)) {
                              return "Обязательно минимум 2 варианта";
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saveManualQuestion,
                  icon: const Icon(Icons.check, color: Colors.white),
                  label: const Text(
                    "Добавить вопрос в список",
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGreen,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard(ColorScheme colorScheme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border.withOpacity(0.3)),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.library_books, size: 48, color: Colors.grey),
              SizedBox(height: 12),
              Text(
                "Список вопросов пуст",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                "Загрузите файл или добавьте вопросы вручную, чтобы они появились здесь.",
                style: TextStyle(color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionsList(ColorScheme colorScheme) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widget.customQuestions.length,
      itemBuilder: (ctx, idx) {
        final q = widget.customQuestions[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        "${idx + 1}. ${q.text}",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.accentRed, size: 20),
                      onPressed: () => _deleteQuestion(idx),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...q.options.map((opt) => Padding(
                  padding: const EdgeInsets.only(bottom: 4.0),
                  child: Row(
                    children: [
                      Icon(
                        opt.isCorrect ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 14,
                        color: opt.isCorrect ? AppColors.accentGreen : Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          opt.text,
                          style: TextStyle(
                            fontSize: 12,
                            color: opt.isCorrect 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade800)
                                : colorScheme.onSurface.withOpacity(0.8),
                            fontWeight: opt.isCorrect ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
              ],
            ),
          ),
        );
      },
    );
  }
}
