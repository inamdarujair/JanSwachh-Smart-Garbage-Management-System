class QuizQuestionModel {
  final int id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String difficulty;

  QuizQuestionModel({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.difficulty,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    final opts = (json['options'] as List? ?? []).map((e) => e.toString()).toList();
    return QuizQuestionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      question: json['question']?.toString() ?? '',
      options: opts,
      correctIndex: (json['correct_index'] as num?)?.toInt() ?? 0,
      explanation: json['explanation']?.toString() ?? '',
      difficulty: json['difficulty']?.toString() ?? 'medium',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'options': options,
        'correct_index': correctIndex,
        'explanation': explanation,
        'difficulty': difficulty,
      };
}

class QuizQuestionResultModel {
  final String question;
  final List<String> options;
  final int selectedIndex;
  final int correctIndex;
  final bool isCorrect;
  final String explanation;

  QuizQuestionResultModel({
    required this.question,
    required this.options,
    required this.selectedIndex,
    required this.correctIndex,
    required this.isCorrect,
    required this.explanation,
  });

  factory QuizQuestionResultModel.fromJson(Map<String, dynamic> json) {
    return QuizQuestionResultModel(
      question: json['question']?.toString() ?? '',
      options: (json['options'] as List? ?? []).map((e) => e.toString()).toList(),
      selectedIndex: (json['selectedIndex'] as num?)?.toInt() ?? -1,
      correctIndex: (json['correctIndex'] as num?)?.toInt() ?? 0,
      isCorrect: json['isCorrect'] == true,
      explanation: json['explanation']?.toString() ?? '',
    );
  }
}

class QuizAttemptModel {
  final String id;
  final String difficulty;
  final String topic;
  final int totalQuestions;
  final int correctAnswers;
  final double scorePercentage;
  final String modelUsed;
  final List<QuizQuestionResultModel> results;
  final DateTime createdAt;

  QuizAttemptModel({
    required this.id,
    required this.difficulty,
    required this.topic,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.scorePercentage,
    this.modelUsed = '',
    this.results = const [],
    required this.createdAt,
  });

  factory QuizAttemptModel.fromJson(Map<String, dynamic> json) {
    return QuizAttemptModel(
      id: (json['attemptId'] ?? json['_id'] ?? json['id'] ?? '').toString(),
      difficulty: json['difficulty']?.toString() ?? 'medium',
      topic: json['topic']?.toString() ?? 'Smart Waste Management',
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 0,
      correctAnswers: (json['correctAnswers'] as num?)?.toInt() ?? 0,
      scorePercentage: (json['scorePercentage'] as num?)?.toDouble() ?? 0.0,
      modelUsed: json['modelUsed']?.toString() ?? '',
      results: (json['results'] as List? ?? [])
          .map((e) => QuizQuestionResultModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
