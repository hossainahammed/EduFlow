import 'dart:async';
import 'dart:io';

import 'package:edu_flow/core/constants/app_constants.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/errors/error_mapper.dart';
import 'package:edu_flow/core/network/api_logger.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/downloads/data/models/download_item_model.dart';
import 'package:edu_flow/features/player/data/repositories/player_repository.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DownloadController extends GetxController {
  final AppDatabase _appDatabase;
  final PlayerRepository _playerRepository;
  final LearningDao _learningDao;

  DownloadController({
    required AppDatabase appDatabase,
    required PlayerRepository playerRepository,
    required LearningDao learningDao,
  }) : _appDatabase = appDatabase,
       _playerRepository = playerRepository,
       _learningDao = learningDao;

  final RxMap<String, DownloadItemModel> downloads =
      <String, DownloadItemModel>{}.obs;
  final RxList<SyncMutationItem> outboxItems = <SyncMutationItem>[].obs;

  final Map<String, http.Client> _activeClients = {};
  final Set<String> _pausedLessonIds = {};

  @override
  void onInit() {
    super.onInit();
    loadDownloads();
  }

  Future<void> loadDownloads() async {
    final db = await _appDatabase.database;
    // Recover any interrupted downloads from an unexpected app kill
    await db.update(
      'offline_downloads',
      {'status': 'paused'},
      where: "status = 'downloading'",
    );

    final rows = await db.query(
      'offline_downloads',
      orderBy: 'updated_at DESC',
    );
    final nextMap = <String, DownloadItemModel>{};
    for (final row in rows) {
      final item = DownloadItemModel.fromDb(row);
      nextMap[item.lessonId] = item;
    }
    downloads.assignAll(nextMap);
    await refreshOutbox();
  }

  Future<void> refreshOutbox() async {
    final items = await _learningDao.getAllOutboxMutations();
    outboxItems.assignAll(items);
  }

  DownloadItemModel? getDownload(String lessonId) => downloads[lessonId];

  Future<File?> getCompletedLocalFile(String lessonId) async {
    final item = downloads[lessonId];
    if (item == null || !item.isCompleted) return null;
    final file = File(item.localPath);
    if (await file.exists() && await file.length() > 0) {
      return file;
    }
    return null;
  }

  /// Downloads or resumes a lesson media file using HTTP `Range: bytes=<offset>-`
  /// (`206 Partial Content`) against the signed stream URL from playback.
  Future<void> startOrResumeDownload({
    required LessonModel lesson,
    required CourseModel course,
  }) async {
    if (_activeClients.containsKey(lesson.id)) return;
    _pausedLessonIds.remove(lesson.id);

    try {
      // Fetch fresh signed URL from `/lessons/{id}/playback` (handles expired tokens)
      final playback = await _playerRepository.fetchPlaybackInfo(lesson.id);
      final streamUrl = playback.url.trim();
      if (streamUrl.isEmpty) {
        throw const ApiException(
          code: 'NO_DOWNLOAD_URL',
          message: 'This lesson does not have a downloadable media stream.',
        );
      }

      final docsDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(docsDir.path, 'offline_media'));
      if (!await mediaDir.exists()) {
        await mediaDir.create(recursive: true);
      }

      final ext = _extensionForMime(playback.mimeType, lesson.type);
      final filePath = p.join(mediaDir.path, '${lesson.id}$ext');
      final file = File(filePath);
      final existingBytes = await file.exists() ? await file.length() : 0;

      // If already fully downloaded, mark completed immediately
      if (playback.sizeBytes > 0 && existingBytes >= playback.sizeBytes) {
        final done = DownloadItemModel(
          lessonId: lesson.id,
          mediaId: lesson.mediaId ?? playback.lessonId,
          courseId: course.id,
          title: lesson.title,
          mimeType: playback.mimeType,
          localPath: filePath,
          downloadedBytes: existingBytes,
          totalBytes: playback.sizeBytes,
          status: 'completed',
          updatedAt: DateTime.now().toUtc(),
        );
        await _saveDownload(done);
        return;
      }

      var item = DownloadItemModel(
        lessonId: lesson.id,
        mediaId: lesson.mediaId ?? playback.lessonId,
        courseId: course.id,
        title: lesson.title,
        mimeType: playback.mimeType,
        localPath: filePath,
        downloadedBytes: existingBytes,
        totalBytes: playback.sizeBytes,
        status: 'downloading',
        updatedAt: DateTime.now().toUtc(),
      );
      await _saveDownload(item);

      final client = http.Client();
      _activeClients[lesson.id] = client;

      final request = http.Request('GET', Uri.parse(streamUrl));
      if (existingBytes > 0) {
        request.headers['Range'] = 'bytes=$existingBytes-';
        ApiLogger.logInfo(
          'Resuming offline download for "${lesson.title}" from byte $existingBytes',
        );
      } else {
        ApiLogger.logInfo('Starting offline download for "${lesson.title}"');
      }

      final streamedResponse = await client
          .send(request)
          .timeout(AppConstants.downloadTimeout);

      if (streamedResponse.statusCode != 200 &&
          streamedResponse.statusCode != 206) {
        throw ApiException(
          statusCode: streamedResponse.statusCode,
          code: 'DOWNLOAD_HTTP_${streamedResponse.statusCode}',
          message:
              'Download interrupted (HTTP ${streamedResponse.statusCode}). Tap Resume to continue.',
        );
      }

      final isPartial = streamedResponse.statusCode == 206;
      final totalBytes = _resolveTotalBytes(
        streamedResponse,
        existingBytes: isPartial ? existingBytes : 0,
        fallbackSize: playback.sizeBytes,
      );
      var received = isPartial ? existingBytes : 0;

      final sink = file.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );

      var lastPersistAt = DateTime.now();

      try {
        await for (final chunk in streamedResponse.stream) {
          if (_pausedLessonIds.contains(lesson.id)) {
            break;
          }
          sink.add(chunk);
          received += chunk.length;

          final now = DateTime.now();
          if (now.difference(lastPersistAt).inMilliseconds >= 350) {
            lastPersistAt = now;
            item = item.copyWith(
              downloadedBytes: received,
              totalBytes: totalBytes > 0 ? totalBytes : received,
              status: 'downloading',
              clearError: true,
              updatedAt: now.toUtc(),
            );
            await _saveDownload(item);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (_pausedLessonIds.contains(lesson.id)) {
        item = item.copyWith(
          downloadedBytes: received,
          totalBytes: totalBytes,
          status: 'paused',
          updatedAt: DateTime.now().toUtc(),
        );
        await _saveDownload(item);
        ApiLogger.logInfo(
          'Paused download "${lesson.title}" at $received / $totalBytes bytes',
        );
        return;
      }

      item = item.copyWith(
        downloadedBytes: received,
        totalBytes: totalBytes > 0 ? totalBytes : received,
        status: 'completed',
        clearError: true,
        updatedAt: DateTime.now().toUtc(),
      );
      await _saveDownload(item);
      ApiLogger.logInfo('Completed offline download "${lesson.title}"');
    } catch (e) {
      if (_pausedLessonIds.contains(lesson.id)) {
        final current = downloads[lesson.id];
        if (current != null) {
          await _saveDownload(
            current.copyWith(
              status: 'paused',
              clearError: true,
              updatedAt: DateTime.now().toUtc(),
            ),
          );
        }
        return;
      }

      final mapped = ErrorMapper.fromException(e);
      final current = downloads[lesson.id];
      if (current != null) {
        final file = File(current.localPath);
        final savedBytes = await file.exists()
            ? await file.length()
            : current.downloadedBytes;
        await _saveDownload(
          current.copyWith(
            downloadedBytes: savedBytes,
            status: 'failed',
            errorMessage: mapped.message,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
      }
      Get.snackbar(
        'Download interrupted',
        'Progress saved — tap Resume anytime to continue from where it stopped.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      _activeClients.remove(lesson.id)?.close();
    }
  }

  Future<void> pauseDownload(String lessonId) async {
    _pausedLessonIds.add(lessonId);
    _activeClients.remove(lessonId)?.close();
    final current = downloads[lessonId];
    if (current != null) {
      final file = File(current.localPath);
      final bytes = await file.exists()
          ? await file.length()
          : current.downloadedBytes;
      await _saveDownload(
        current.copyWith(
          downloadedBytes: bytes,
          status: 'paused',
          clearError: true,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    }
  }

  Future<void> resumeFromTab(DownloadItemModel item) async {
    final lesson = await _learningDao.getLessonById(item.lessonId);
    final course = await _learningDao.getCourseById(item.courseId);
    if (lesson == null || course == null) {
      Get.snackbar(
        'Metadata missing',
        'Open the course once to refresh lesson details.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    await startOrResumeDownload(lesson: lesson, course: course);
  }

  Future<void> deleteDownload(String lessonId) async {
    await pauseDownload(lessonId);
    final item = downloads.remove(lessonId);
    if (item != null) {
      final file = File(item.localPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    final db = await _appDatabase.database;
    await db.delete(
      'offline_downloads',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
    );
  }

  Future<void> openDownloadedLesson(DownloadItemModel item) async {
    final lesson = await _learningDao.getLessonById(item.lessonId);
    final course = await _learningDao.getCourseById(item.courseId);
    if (lesson == null || course == null) return;
    Get.toNamed(
      '/lesson-player',
      arguments: {'lesson': lesson, 'course': course},
    );
  }

  int _resolveTotalBytes(
    http.StreamedResponse response, {
    required int existingBytes,
    required int fallbackSize,
  }) {
    final contentRange = response.headers['content-range'];
    if (contentRange != null && contentRange.contains('/')) {
      final totalStr = contentRange.split('/').last.trim();
      final parsed = int.tryParse(totalStr);
      if (parsed != null && parsed > 0) return parsed;
    }
    final len = response.contentLength ?? 0;
    if (len > 0) return existingBytes + len;
    return fallbackSize;
  }

  String _extensionForMime(String mimeType, String lessonType) {
    final m = mimeType.toLowerCase();
    if (m.contains('mp4')) return '.mp4';
    if (m.contains('webm')) return '.webm';
    if (m.contains('mpeg') || m.contains('mp3')) return '.mp3';
    if (m.contains('aac') || m.contains('m4a')) return '.m4a';
    if (m.contains('ogg')) return '.ogg';
    if (m.contains('pdf')) return '.pdf';
    return lessonType == 'audio' ? '.mp3' : '.mp4';
  }

  Future<void> _saveDownload(DownloadItemModel item) async {
    downloads[item.lessonId] = item;
    final db = await _appDatabase.database;
    await db.insert(
      'offline_downloads',
      item.toDb(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  void onClose() {
    for (final client in _activeClients.values) {
      client.close();
    }
    _activeClients.clear();
    super.onClose();
  }
}
