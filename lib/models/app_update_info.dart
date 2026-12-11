/// Информация о доступном обновлении ChefBook (парсится из version.json)
class AppUpdateInfo {
  final String version;
  final int buildNumber;
  final String releaseNotesRu;
  final String releaseNotesEn;
  final String? apkFileName;
  final String? apkFileId;
  final String downloadUrl;
  final String driveFolderUrl;
  final int? apkSizeBytes;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.version,
    required this.buildNumber,
    required this.releaseNotesRu,
    required this.releaseNotesEn,
    this.apkFileName,
    this.apkFileId,
    required this.downloadUrl,
    required this.driveFolderUrl,
    this.apkSizeBytes,
    this.publishedAt,
  });

  String releaseNotesFor(String localeCode) {
    if (localeCode == 'en') {
      return releaseNotesEn.trim().isNotEmpty ? releaseNotesEn : releaseNotesRu;
    }
    return releaseNotesRu.trim().isNotEmpty ? releaseNotesRu : releaseNotesEn;
  }

  String? get formattedApkSize {
    final bytes = apkSizeBytes;
    if (bytes == null || bytes <= 0) return null;
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    final kb = bytes / 1024;
    return '${kb.round()} KB';
  }

  factory AppUpdateInfo.fromJson(
    Map<String, dynamic> json, {
    required String fallbackDriveFolderUrl,
  }) {
    final version = (json['version'] ?? '').toString().trim();
    final buildRaw = json['buildNumber'] ?? json['build'] ?? 0;
    final buildNumber = buildRaw is int
        ? buildRaw
        : int.tryParse(buildRaw.toString()) ?? 0;

    // Support releaseNotes as either localized Map {'ru': ..., 'en': ...} or String
    String notesRu = '';
    String notesEn = '';
    final rn = json['releaseNotes'];
    if (rn is Map) {
      notesRu = (rn['ru'] ?? '').toString().trim();
      notesEn = (rn['en'] ?? '').toString().trim();
    } else if (rn is String) {
      notesRu = rn.trim();
      notesEn = rn.trim();
    }
    if (json['releaseNotesRu'] != null && notesRu.isEmpty) {
      notesRu = json['releaseNotesRu'].toString().trim();
    }
    if (json['releaseNotesEn'] != null && notesEn.isEmpty) {
      notesEn = json['releaseNotesEn'].toString().trim();
    }

    final apkFileId = json['apkFileId']?.toString().trim();
    final apkFileName = json['apkFileName']?.toString().trim();
    final driveFolderUrl = (json['driveFolderUrl']?.toString().trim().isNotEmpty ?? false)
        ? json['driveFolderUrl'].toString().trim()
        : fallbackDriveFolderUrl;

    String downloadUrl = (json['downloadUrl'] ?? '').toString().trim();
    if (downloadUrl.isEmpty && apkFileId != null && apkFileId.isNotEmpty) {
      downloadUrl = 'https://drive.google.com/uc?export=download&id=$apkFileId';
    }
    if (downloadUrl.isEmpty) {
      downloadUrl = driveFolderUrl;
    }

    final sizeRaw = json['apkSizeBytes'] ?? json['sizeBytes'];
    final apkSizeBytes = sizeRaw is int
        ? sizeRaw
        : int.tryParse(sizeRaw?.toString() ?? '');

    final publishedAt =
        DateTime.tryParse(json['publishedAt']?.toString() ?? '')?.toUtc();

    return AppUpdateInfo(
      version: version,
      buildNumber: buildNumber,
      releaseNotesRu: notesRu,
      releaseNotesEn: notesEn,
      apkFileName: apkFileName,
      apkFileId: apkFileId,
      downloadUrl: downloadUrl,
      driveFolderUrl: driveFolderUrl,
      apkSizeBytes: apkSizeBytes,
      publishedAt: publishedAt,
    );
  }
}
