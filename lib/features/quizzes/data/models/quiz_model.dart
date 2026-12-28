class QuizSummaryModel {
  final String id;
  final String courseId;
  final String title;
  final String? description;
  final int timeLimitSeconds;
  final int passPercent;
  final int maxAttempts;
  final int questionCount;
  final int totalPoints;
  final int attemptsUsed;
  final int? bestPercent;
  final bool passed;

  const QuizSummaryModel({
    required this.id,
    required this.courseId,
    required this.title,
    this.description,
    required this.timeLimitSeconds,
    required this.passPercent,
    required this.maxAttempts,
    required this.questionCount,
    required this.totalPoints,
    required this.attemptsUsed,
    this.bestPercent,
    required this.passed,
  });

  factory QuizSummaryModel.fromJson(Map<String, dynamic> json) {
    return QuizSummaryModel(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Quiz',
      description: json['description']?.toString(),
      timeLimitSeconds: (json['timeLimitSeconds'] as num?)?.toInt() ?? 0,
      passPercent: (json['passPercent'] as num?)?.toInt() ?? 60,
      maxAttempts: (json['maxAttempts'] as num?)?.toInt() ?? 0,
      questionCount: (json['questionCount'] as num?)?.toInt() ?? 0,
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
      attemptsUsed: (json['attemptsUsed'] as num?)?.toInt() ?? 0,
      bestPercent: (json['bestPercent'] as num?)?.toInt(),
      passed: json['passed'] == true,
    );
  }
}

class QuizQuestionModel {
  final String id;
  final String text;
  final List<String> options;
  final int points;
  final bool isMultiple;
  final List<int>? correct;
  final String? explanation;

  const QuizQuestionModel({
    required this.id,
    required this.text,
    required this.options,
    required this.points,
    required this.isMultiple,
    this.correct,
    this.explanation,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    return QuizQuestionModel(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      options: (json['options'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      points: (json['points'] as num?)?.toInt() ?? 1,
      isMultiple: json['isMultiple'] == true,
      correct: (json['correct'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList(),
      explanation: json['explanation']?.toString(),
    );
  }
}

class QuizAnswerModel {
  final String questionId;
  final List<int> selected;

  const QuizAnswerModel({
    required this.questionId,
    required this.selected,
  });

  factory QuizAnswerModel.fromJson(Map<String, dynamic> json) {
    return QuizAnswerModel(
      questionId: json['questionId']?.toString() ?? '',
      selected: (json['selected'] as List<dynamic>? ?? [])
          .map((e) => (e as num).toInt())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'questionId': questionId,
    'selected': selected,
  };
}

class QuizAttemptModel {
  final String id;
  final String quizId;
  final String status; // in_progress | submitted | graded | expired
  final DateTime? startedAt;
  final DateTime? expiresAt;
  final DateTime? submittedAt;
  final DateTime? serverTime;
  final int? score;
  final int? totalPoints;
  final int? percent;
  final bool? passed;
  final List<QuizAnswerModel> answers;
  final List<QuizQuestionModel> questions;

  const QuizAttemptModel({
    required this.id,
    required this.quizId,
    required this.status,
    this.startedAt,
    this.expiresAt,
    this.submittedAt,
    this.serverTime,
    this.score,
    this.totalPoints,
    this.percent,
    this.passed,
    required this.answers,
    required this.questions,
  });

  bool get isInProgress => status == 'in_progress';

  factory QuizAttemptModel.fromJson(Map<String, dynamic> json) {
    return QuizAttemptModel(
      id: json['id']?.toString() ?? '',
      quizId: json['quizId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'in_progress',
      startedAt: DateTime.tryParse(json['startedAt']?.toString() ?? ''),
      expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? ''),
      submittedAt: DateTime.tryParse(json['submittedAt']?.toString() ?? ''),
      serverTime: DateTime.tryParse(json['serverTime']?.toString() ?? ''),
      score: (json['score'] as num?)?.toInt(),
      totalPoints: (json['totalPoints'] as num?)?.toInt(),
      percent: (json['percent'] as num?)?.toInt(),
      passed: json['passed'] as bool?,
      answers: (json['answers'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(QuizAnswerModel.fromJson)
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(QuizQuestionModel.fromJson)
          .toList(),
    );
  }
}

class QuizClockHelper {
  QuizClockHelper._();

  /// Computes `serverNow - localNow` in milliseconds so device clock drift
  /// never skews the server-enforced exam countdown.
  static int computeClockOffsetMs({
    required DateTime serverTime,
    DateTime? localNow,
  }) {
    final now = (localNow ?? DateTime.now()).toUtc();
    return serverTime.toUtc().difference(now).inMilliseconds;
  }

  static int remainingSeconds({
    required DateTime expiresAt,
    required int clockOffsetMs,
    DateTime? localNow,
  }) {
    final adjustedNow = (localNow ?? DateTime.now())
        .toUtc()
        .add(Duration(milliseconds: clockOffsetMs));
    final diff = expiresAt.toUtc().difference(adjustedNow).inSeconds;
    return diff < 0 ? 0 : diff;
  }
}
