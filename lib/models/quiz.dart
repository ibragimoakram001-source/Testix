import 'question.dart';

class Quiz {
  final String id;
  String name;
  final List<Question> questions;

  Quiz({
    required this.id,
    required this.name,
    required this.questions,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'questions': questions.map((q) => q.toJson()).toList(),
  };

  factory Quiz.fromJson(Map<String, dynamic> json) => Quiz(
    id: json['id'] as String,
    name: json['name'] as String,
    questions: (json['questions'] as List)
        .map((q) => Question.fromJson(q as Map<String, dynamic>))
        .toList(),
  );
}
