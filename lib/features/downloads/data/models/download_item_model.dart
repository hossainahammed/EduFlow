class DownloadItemModel {
  final String lessonId;
  final String mediaId;
  final String courseId;
  final String title;
  final String? mimeType;
  final String localPath;
  final int downloadedBytes;
  final int totalBytes;
  final String status; // queued | downloading | paused | completed | failed
  final String? errorMessage;
  final DateTime updatedAt;

  const DownloadItemModel({
    required this.lessonId,
    required this.mediaId,
    required this.courseId,
    required this.title,
    this.mimeType,
    required this.localPath,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.status,
    this.errorMessage,
    required this.updatedAt,
  });

  bool get isCompleted => status == 'completed';
  bool get isDownloading => status == 'downloading';
  bool get isPaused => status == 'paused';
  bool get isFailed => status == 'failed';

  double get progressRatio {
    if (isCompleted) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  int get progressPercent => (progressRatio * 100).round();

  String get formattedProgress {
    String fmt(int bytes) {
      if (bytes <= 0) return '0 B';
      if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }

    if (totalBytes > 0) {
      return '${fmt(downloadedBytes)} / ${fmt(totalBytes)}';
    }
    return fmt(downloadedBytes);
  }

  DownloadItemModel copyWith({
    String? localPath,
    int? downloadedBytes,
    int? totalBytes,
    String? status,
    String? errorMessage,
    bool clearError = false,
    DateTime? updatedAt,
  }) {
    return DownloadItemModel(
      lessonId: lessonId,
      mediaId: mediaId,
      courseId: courseId,
      title: title,
      mimeType: mimeType,
      localPath: localPath ?? this.localPath,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DownloadItemModel.fromDb(Map<String, Object?> map) {
    return DownloadItemModel(
      lessonId: map['lesson_id'] as String,
      mediaId: map['media_id'] as String,
      courseId: map['course_id'] as String,
      title: map['title'] as String,
      mimeType: map['mime_type'] as String?,
      localPath: map['local_path'] as String,
      downloadedBytes: (map['downloaded_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (map['total_bytes'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'paused',
      errorMessage: map['error_message'] as String?,
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, Object?> toDb() => {
    'lesson_id': lessonId,
    'media_id': mediaId,
    'course_id': courseId,
    'title': title,
    'mime_type': mimeType,
    'local_path': localPath,
    'downloaded_bytes': downloadedBytes,
    'total_bytes': totalBytes,
    'status': status,
    'error_message': errorMessage,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}
