import 'dart:convert';

import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:sqflite/sqflite.dart';

class LearningDao {
  final AppDatabase _appDatabase;

  LearningDao({required AppDatabase appDatabase}) : _appDatabase = appDatabase;

  Future<void> upsertCourses(List<CourseModel> courses) async {
    if (courses.isEmpty) return;
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final course in courses) {
        batch.insert(
          'courses',
          course.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertCourse(CourseModel course) async {
    final db = await _appDatabase.database;
    await db.insert(
      'courses',
      course.toDb(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertLessons(List<LessonModel> lessons) async {
    if (lessons.isEmpty) return;
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final lesson in lessons) {
        batch.insert(
          'lessons',
          lesson.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertEnrollment({
    required String id,
    required String courseId,
    required int rev,
    required String createdAt,
    required String updatedAt,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.insert(
        'enrollments',
        {
          'id': id,
          'course_id': courseId,
          'rev': rev,
          'created_at': createdAt,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.update(
        'courses',
        {'is_enrolled': 1},
        where: 'id = ?',
        whereArgs: [courseId],
      );
    });
  }

  Future<void> removeEnrollment(String courseId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete(
        'enrollments',
        where: 'course_id = ?',
        whereArgs: [courseId],
      );
      await txn.update(
        'courses',
        {'is_enrolled': 0},
        where: 'id = ?',
        whereArgs: [courseId],
      );
    });
  }

  Future<void> upsertProgress(LessonProgressModel progress) async {
    final db = await _appDatabase.database;
    var resolvedCourseId = progress.courseId;
    if (resolvedCourseId.isEmpty) {
      final rows = await db.query(
        'lessons',
        columns: ['course_id'],
        where: 'id = ?',
        whereArgs: [progress.lessonId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        resolvedCourseId = rows.first['course_id'] as String? ?? '';
      }
    }

    final toSave = LessonProgressModel(
      lessonId: progress.lessonId,
      courseId: resolvedCourseId,
      serverId: progress.serverId,
      positionSeconds: progress.positionSeconds,
      status: progress.status,
      rev: progress.rev,
      clientUpdatedAt: progress.clientUpdatedAt,
      updatedAt: progress.updatedAt,
      isDirty: progress.isDirty,
    );

    await db.insert(
      'lesson_progress',
      toSave.toDb(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> applySyncChanges(List<Map<String, dynamic>> changes) async {
    if (changes.isEmpty) return;
    final db = await _appDatabase.database;

    await db.transaction((txn) async {
      for (final change in changes) {
        final entity = change['entity']?.toString() ?? '';
        final id = change['id']?.toString() ?? '';
        final op = change['op']?.toString() ?? 'upsert';
        final record = change['record'];

        if (op == 'delete') {
          await _applyDelete(txn, entity, id);
          continue;
        }

        if (record is! Map<String, dynamic>) continue;
        await _applyUpsert(txn, entity, record);
      }
    });
  }

  Future<void> _applyDelete(
    Transaction txn,
    String entity,
    String id,
  ) async {
    switch (entity) {
      case 'course':
        await txn.delete('courses', where: 'id = ?', whereArgs: [id]);
        break;
      case 'lesson':
        await txn.delete('lessons', where: 'id = ?', whereArgs: [id]);
        break;
      case 'enrollment':
        final rows = await txn.query(
          'enrollments',
          columns: ['course_id'],
          where: 'id = ?',
          whereArgs: [id],
        );
        await txn.delete('enrollments', where: 'id = ?', whereArgs: [id]);
        for (final row in rows) {
          final courseId = row['course_id'] as String?;
          if (courseId != null) {
            await txn.update(
              'courses',
              {'is_enrolled': 0},
              where: 'id = ?',
              whereArgs: [courseId],
            );
          }
        }
        break;
      case 'progress':
      case 'lesson_progress':
        await txn.delete(
          'lesson_progress',
          where: 'server_id = ? OR lesson_id = ?',
          whereArgs: [id, id],
        );
        break;
    }
  }

  Future<void> _applyUpsert(
    Transaction txn,
    String entity,
    Map<String, dynamic> record,
  ) async {
    switch (entity) {
      case 'course':
        final course = CourseModel.fromJson(record);
        final existingEnroll = await txn.query(
          'enrollments',
          where: 'course_id = ?',
          whereArgs: [course.id],
          limit: 1,
        );
        final merged = existingEnroll.isNotEmpty
            ? course.copyWith(isEnrolled: true)
            : course;
        await txn.insert(
          'courses',
          merged.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        break;
      case 'lesson':
        final lesson = LessonModel.fromJson(record);
        await txn.insert(
          'lessons',
          lesson.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        break;
      case 'enrollment':
        final courseId = record['courseId']?.toString() ?? '';
        if (courseId.isEmpty) break;
        final now = DateTime.now().toUtc().toIso8601String();
        await txn.insert(
          'enrollments',
          {
            'id': record['id']?.toString() ?? courseId,
            'course_id': courseId,
            'rev': (record['rev'] as num?)?.toInt() ?? 0,
            'created_at': record['createdAt']?.toString() ?? now,
            'updated_at': record['updatedAt']?.toString() ?? now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.update(
          'courses',
          {'is_enrolled': 1},
          where: 'id = ?',
          whereArgs: [courseId],
        );
        break;
      case 'progress':
      case 'lesson_progress':
        final lessonId = record['lessonId']?.toString() ?? '';
        if (lessonId.isEmpty) break;
        var courseId = record['courseId']?.toString() ?? '';
        if (courseId.isEmpty) {
          final lessonRows = await txn.query(
            'lessons',
            columns: ['course_id'],
            where: 'id = ?',
            whereArgs: [lessonId],
            limit: 1,
          );
          if (lessonRows.isNotEmpty) {
            courseId = lessonRows.first['course_id'] as String? ?? '';
          }
        }
        // Preserve dirty local edits if unsynced outbox entry still pending
        final localRows = await txn.query(
          'lesson_progress',
          where: 'lesson_id = ?',
          whereArgs: [lessonId],
          limit: 1,
        );
        if (localRows.isNotEmpty && (localRows.first['is_dirty'] as num?) == 1) {
          break;
        }
        final progress = LessonProgressModel.fromJson(
          record,
          courseId: courseId,
        );
        await txn.insert(
          'lesson_progress',
          progress.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        break;
    }
  }

  Future<List<CourseModel>> queryCourses({
    String? search,
    String? category,
    String? level,
    String sort = 'newest',
  }) async {
    final db = await _appDatabase.database;
    final where = <String>[];
    final args = <Object?>[];

    if (search != null && search.trim().isNotEmpty) {
      final q = '%${search.trim().toLowerCase()}%';
      where.add(
        '(LOWER(title) LIKE ? OR LOWER(description) LIKE ? OR LOWER(category) LIKE ? OR LOWER(instructor_name) LIKE ?)',
      );
      args.addAll([q, q, q, q]);
    }
    if (category != null && category.isNotEmpty && category != 'All') {
      where.add('category = ?');
      args.add(category);
    }
    if (level != null && level.isNotEmpty && level != 'all') {
      where.add('level = ?');
      args.add(level);
    }

    String orderBy;
    switch (sort) {
      case 'oldest':
        orderBy = 'created_at ASC';
        break;
      case 'title':
        orderBy = 'title ASC';
        break;
      case 'popular':
        orderBy = 'student_count DESC, created_at DESC';
        break;
      case 'rating':
        orderBy = 'COALESCE(rating_average, 0) DESC, created_at DESC';
        break;
      default:
        orderBy = 'created_at DESC';
    }

    final rows = await db.query(
      'courses',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );
    return rows.map(CourseModel.fromDb).toList();
  }

  Future<CourseModel?> getCourseById(String courseId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'courses',
      where: 'id = ?',
      whereArgs: [courseId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return CourseModel.fromDb(rows.first);
  }

  Future<List<LessonModel>> getLessonsForCourse(String courseId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'lessons',
      where: 'course_id = ?',
      whereArgs: [courseId],
      orderBy: 'position ASC',
    );
    return rows.map(LessonModel.fromDb).toList();
  }

  Future<LessonModel?> getLessonById(String lessonId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'lessons',
      where: 'id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LessonModel.fromDb(rows.first);
  }

  Future<Map<String, LessonProgressModel>> getCourseProgressMap(
    String courseId,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'lesson_progress',
      where: 'course_id = ?',
      whereArgs: [courseId],
    );
    final result = <String, LessonProgressModel>{};
    for (final row in rows) {
      final item = LessonProgressModel.fromDb(row);
      result[item.lessonId] = item;
    }
    return result;
  }

  Future<LessonProgressModel?> getLessonProgress(String lessonId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'lesson_progress',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LessonProgressModel.fromDb(rows.first);
  }

  Future<List<EnrolledCourseSummary>> getEnrolledCourses() async {
    final db = await _appDatabase.database;
    final courseRows = await db.rawQuery('''
      SELECT c.* FROM courses c
      LEFT JOIN enrollments e ON e.course_id = c.id
      WHERE c.is_enrolled = 1 OR e.course_id IS NOT NULL
      ORDER BY COALESCE(e.updated_at, c.updated_at) DESC
    ''');

    final summaries = <EnrolledCourseSummary>[];
    for (final row in courseRows) {
      final course = CourseModel.fromDb(row);
      final lessons = await getLessonsForCourse(course.id);
      final progressMap = await getCourseProgressMap(course.id);
      final total = lessons.isNotEmpty ? lessons.length : course.lessonCount;
      final completed = progressMap.values
          .where((p) => p.isCompleted)
          .length;
      final percent = total > 0 ? ((completed * 100) ~/ total).clamp(0, 100) : 0;
      summaries.add(
        EnrolledCourseSummary(
          course: course.copyWith(isEnrolled: true),
          percent: percent,
          completedLessons: completed,
          totalLessons: total,
        ),
      );
    }
    return summaries;
  }

  Future<ContinueLearningItem?> getContinueLearningItem() async {
    final db = await _appDatabase.database;
    // 1) Most recently updated in-progress lesson
    final recentProgress = await db.query(
      'lesson_progress',
      where: "status != 'completed'",
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (recentProgress.isNotEmpty) {
      final progress = LessonProgressModel.fromDb(recentProgress.first);
      final lesson = await getLessonById(progress.lessonId);
      if (lesson != null) {
        final course = await getCourseById(lesson.courseId);
        if (course != null) {
          return ContinueLearningItem(
            course: course,
            lesson: lesson,
            progress: progress,
          );
        }
      }
    }

    // 2) Fallback: first incomplete lesson of most recently enrolled course
    final enrolled = await getEnrolledCourses();
    for (final item in enrolled) {
      final lessons = await getLessonsForCourse(item.course.id);
      if (lessons.isEmpty) continue;
      final progressMap = await getCourseProgressMap(item.course.id);
      final nextLesson = lessons.firstWhere(
        (l) => !(progressMap[l.id]?.isCompleted ?? false),
        orElse: () => lessons.first,
      );
      return ContinueLearningItem(
        course: item.course,
        lesson: nextLesson,
        progress: progressMap[nextLesson.id],
      );
    }
    return null;
  }

  // --- Sync Outbox Queue ---

  Future<void> enqueueMutation({
    required String mutationId,
    required String type,
    required String entityId,
    required Map<String, dynamic> payload,
    int? baseRev,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      // Coalesce repeated pending progress updates for the same lesson
      if (type == 'progress.upsert') {
        await txn.delete(
          'sync_outbox',
          where: "type = ? AND entity_id = ? AND status = 'pending'",
          whereArgs: [type, entityId],
        );
      }
      await txn.insert(
        'sync_outbox',
        {
          'mutation_id': mutationId,
          'type': type,
          'entity_id': entityId,
          'payload_json': jsonEncode(payload),
          'base_rev': baseRev,
          'status': 'pending',
          'error_message': null,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<SyncMutationItem>> getPendingMutations() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'sync_outbox',
      where: "status = 'pending'",
      orderBy: 'created_at ASC',
    );
    return rows.map(_mapMutationRow).toList();
  }

  Future<List<SyncMutationItem>> getAllOutboxMutations() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'sync_outbox',
      orderBy: 'created_at DESC',
    );
    return rows.map(_mapMutationRow).toList();
  }

  Future<int> getPendingMutationCount() async {
    final db = await _appDatabase.database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) as cnt FROM sync_outbox WHERE status = 'pending'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> deleteOutboxMutation(String mutationId) async {
    final db = await _appDatabase.database;
    await db.delete(
      'sync_outbox',
      where: 'mutation_id = ?',
      whereArgs: [mutationId],
    );
  }

  Future<void> markOutboxRejected(String mutationId, String message) async {
    final db = await _appDatabase.database;
    await db.update(
      'sync_outbox',
      {'status': 'rejected', 'error_message': message},
      where: 'mutation_id = ?',
      whereArgs: [mutationId],
    );
  }

  SyncMutationItem _mapMutationRow(Map<String, Object?> row) {
    final rawPayload = row['payload_json'] as String? ?? '{}';
    final decoded = jsonDecode(rawPayload);
    return SyncMutationItem(
      mutationId: row['mutation_id'] as String,
      type: row['type'] as String,
      entityId: row['entity_id'] as String,
      payload: decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
      baseRev: (row['base_rev'] as num?)?.toInt(),
      status: row['status'] as String? ?? 'pending',
      errorMessage: row['error_message'] as String?,
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
