class CourseModel {
  final String id;
  final String title;
  final String description;
  final String category;
  final String level;
  final String status;
  final String? thumbnailUrl;
  final String instructorId;
  final String instructorName;
  final int lessonCount;
  final int studentCount;
  final bool isEnrolled;
  final bool isBookmarked;
  final int price;
  final double? ratingAverage;
  final int ratingCount;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CourseModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.level,
    required this.status,
    this.thumbnailUrl,
    required this.instructorId,
    required this.instructorName,
    required this.lessonCount,
    required this.studentCount,
    required this.isEnrolled,
    required this.isBookmarked,
    required this.price,
    this.ratingAverage,
    required this.ratingCount,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPaid => price > 0;

  CourseModel copyWith({
    bool? isEnrolled,
    bool? isBookmarked,
    int? studentCount,
    int? rev,
  }) {
    return CourseModel(
      id: id,
      title: title,
      description: description,
      category: category,
      level: level,
      status: status,
      thumbnailUrl: thumbnailUrl,
      instructorId: instructorId,
      instructorName: instructorName,
      lessonCount: lessonCount,
      studentCount: studentCount ?? this.studentCount,
      isEnrolled: isEnrolled ?? this.isEnrolled,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      price: price,
      ratingAverage: ratingAverage,
      ratingCount: ratingCount,
      rev: rev ?? this.rev,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    return CourseModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      level: json['level']?.toString() ?? 'beginner',
      status: json['status']?.toString() ?? 'published',
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      instructorId: json['instructorId']?.toString() ?? '',
      instructorName: json['instructorName']?.toString() ?? 'Instructor',
      lessonCount: (json['lessonCount'] as num?)?.toInt() ?? 0,
      studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
      isEnrolled: json['isEnrolled'] == true,
      isBookmarked: json['isBookmarked'] == true,
      price: (json['price'] as num?)?.toInt() ?? 0,
      ratingAverage: (json['ratingAverage'] as num?)?.toDouble(),
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  factory CourseModel.fromDb(Map<String, Object?> map) {
    return CourseModel(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      category: map['category'] as String,
      level: map['level'] as String,
      status: map['status'] as String,
      thumbnailUrl: map['thumbnail_url'] as String?,
      instructorId: map['instructor_id'] as String,
      instructorName: map['instructor_name'] as String,
      lessonCount: (map['lesson_count'] as num?)?.toInt() ?? 0,
      studentCount: (map['student_count'] as num?)?.toInt() ?? 0,
      isEnrolled: (map['is_enrolled'] as num?) == 1,
      isBookmarked: (map['is_bookmarked'] as num?) == 1,
      price: (map['price'] as num?)?.toInt() ?? 0,
      ratingAverage: (map['rating_average'] as num?)?.toDouble(),
      ratingCount: (map['rating_count'] as num?)?.toInt() ?? 0,
      rev: (map['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, Object?> toDb() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'level': level,
    'status': status,
    'thumbnail_url': thumbnailUrl,
    'instructor_id': instructorId,
    'instructor_name': instructorName,
    'lesson_count': lessonCount,
    'student_count': studentCount,
    'is_enrolled': isEnrolled ? 1 : 0,
    'is_bookmarked': isBookmarked ? 1 : 0,
    'price': price,
    'rating_average': ratingAverage,
    'rating_count': ratingCount,
    'rev': rev,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}

class LessonModel {
  final String id;
  final String courseId;
  final String title;
  final String type; // video | article | audio
  final String? content;
  final String? mediaId;
  final int? durationSeconds;
  final int position;
  final bool isPreview;
  final bool isLocked;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  const LessonModel({
    required this.id,
    required this.courseId,
    required this.title,
    required this.type,
    this.content,
    this.mediaId,
    this.durationSeconds,
    required this.position,
    required this.isPreview,
    required this.isLocked,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isVideo => type == 'video';
  bool get isAudio => type == 'audio';
  bool get isArticle => type == 'article';

  factory LessonModel.fromJson(Map<String, dynamic> json) {
    return LessonModel(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'video',
      content: json['content']?.toString(),
      mediaId: json['mediaId']?.toString(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      position: (json['position'] as num?)?.toInt() ?? 0,
      isPreview: json['isPreview'] == true,
      isLocked: json['isLocked'] == true,
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  factory LessonModel.fromDb(Map<String, Object?> map) {
    return LessonModel(
      id: map['id'] as String,
      courseId: map['course_id'] as String,
      title: map['title'] as String,
      type: map['type'] as String,
      content: map['content'] as String?,
      mediaId: map['media_id'] as String?,
      durationSeconds: (map['duration_seconds'] as num?)?.toInt(),
      position: (map['position'] as num?)?.toInt() ?? 0,
      isPreview: (map['is_preview'] as num?) == 1,
      isLocked: (map['is_locked'] as num?) == 1,
      rev: (map['rev'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, Object?> toDb() => {
    'id': id,
    'course_id': courseId,
    'title': title,
    'type': type,
    'content': content,
    'media_id': mediaId,
    'duration_seconds': durationSeconds,
    'position': position,
    'is_preview': isPreview ? 1 : 0,
    'is_locked': isLocked ? 1 : 0,
    'rev': rev,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}

class LessonProgressModel {
  final String lessonId;
  final String courseId;
  final String? serverId;
  final int positionSeconds;
  final String status; // not_started | in_progress | completed
  final int rev;
  final DateTime clientUpdatedAt;
  final DateTime updatedAt;
  final bool isDirty;

  const LessonProgressModel({
    required this.lessonId,
    required this.courseId,
    this.serverId,
    required this.positionSeconds,
    required this.status,
    required this.rev,
    required this.clientUpdatedAt,
    required this.updatedAt,
    this.isDirty = false,
  });

  bool get isCompleted => status == 'completed';

  factory LessonProgressModel.fromJson(
    Map<String, dynamic> json, {
    String courseId = '',
  }) {
    final now = DateTime.now().toUtc();
    return LessonProgressModel(
      lessonId: json['lessonId']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? courseId,
      serverId: json['id']?.toString(),
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'in_progress',
      rev: (json['rev'] as num?)?.toInt() ?? 0,
      clientUpdatedAt:
          DateTime.tryParse(json['clientUpdatedAt']?.toString() ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? now,
      isDirty: false,
    );
  }

  factory LessonProgressModel.fromDb(Map<String, Object?> map) {
    final now = DateTime.now().toUtc();
    return LessonProgressModel(
      lessonId: map['lesson_id'] as String,
      courseId: map['course_id'] as String,
      serverId: map['server_id'] as String?,
      positionSeconds: (map['position_seconds'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'not_started',
      rev: (map['rev'] as num?)?.toInt() ?? 0,
      clientUpdatedAt:
          DateTime.tryParse(map['client_updated_at'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '') ?? now,
      isDirty: (map['is_dirty'] as num?) == 1,
    );
  }

  Map<String, Object?> toDb() => {
    'lesson_id': lessonId,
    'course_id': courseId,
    'server_id': serverId,
    'position_seconds': positionSeconds,
    'status': status,
    'rev': rev,
    'client_updated_at': clientUpdatedAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'is_dirty': isDirty ? 1 : 0,
  };
}

class EnrolledCourseSummary {
  final CourseModel course;
  final int percent;
  final int completedLessons;
  final int totalLessons;

  const EnrolledCourseSummary({
    required this.course,
    required this.percent,
    required this.completedLessons,
    required this.totalLessons,
  });
}

class ContinueLearningItem {
  final CourseModel course;
  final LessonModel lesson;
  final LessonProgressModel? progress;

  const ContinueLearningItem({
    required this.course,
    required this.lesson,
    this.progress,
  });
}

class SyncMutationItem {
  final String mutationId;
  final String type; // enrollment.upsert | progress.upsert
  final String entityId;
  final Map<String, dynamic> payload;
  final int? baseRev;
  final String status; // pending | conflict | rejected
  final String? errorMessage;
  final DateTime createdAt;

  const SyncMutationItem({
    required this.mutationId,
    required this.type,
    required this.entityId,
    required this.payload,
    this.baseRev,
    required this.status,
    this.errorMessage,
    required this.createdAt,
  });
}
