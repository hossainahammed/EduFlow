class PlaybackInfoModel {
  final String lessonId;
  final String kind;
  final String mimeType;
  final int sizeBytes;
  final int durationSeconds;
  final String url;
  final String? hlsUrl;
  final DateTime? urlExpiresAt;
  final int resumeAtSeconds;

  const PlaybackInfoModel({
    required this.lessonId,
    required this.kind,
    required this.mimeType,
    required this.sizeBytes,
    required this.durationSeconds,
    required this.url,
    this.hlsUrl,
    this.urlExpiresAt,
    required this.resumeAtSeconds,
  });

  bool get hasHls => hlsUrl != null && hlsUrl!.trim().isNotEmpty;

  String get preferredStreamUrl => hasHls ? hlsUrl!.trim() : url.trim();

  bool get isUrlExpired {
    if (urlExpiresAt == null) return false;
    return DateTime.now().toUtc().isAfter(
      urlExpiresAt!.toUtc().subtract(const Duration(seconds: 20)),
    );
  }

  factory PlaybackInfoModel.fromJson(Map<String, dynamic> json) {
    return PlaybackInfoModel(
      lessonId: json['lessonId']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'video',
      mimeType: json['mimeType']?.toString() ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      url: json['url']?.toString() ?? '',
      hlsUrl: json['hlsUrl']?.toString(),
      urlExpiresAt: DateTime.tryParse(json['urlExpiresAt']?.toString() ?? ''),
      resumeAtSeconds: (json['resumeAtSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}
