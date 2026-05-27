class Question {
  final int id;
  final String text;
  final List<Option> options;

  Question({
    required this.id,
    required this.text,
    required this.options,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'options': options.map((o) => o.toJson()).toList(),
  };

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as int,
    text: json['text'] as String,
    options: (json['options'] as List)
        .map((o) => Option.fromJson(o as Map<String, dynamic>))
        .toList(),
  );
}

class Option {
  final String text;
  final bool isCorrect;

  Option({
    required this.text,
    required this.isCorrect,
  });

  Map<String, dynamic> toJson() => {
    'text': text,
    'isCorrect': isCorrect,
  };

  factory Option.fromJson(Map<String, dynamic> json) => Option(
    text: json['text'] as String,
    isCorrect: json['isCorrect'] as bool,
  );
}

final List<Question> initialQuestions = [];
