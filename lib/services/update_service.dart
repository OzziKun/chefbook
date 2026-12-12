import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/app_update_info.dart';

/// Результат проверки обновлений ChefBook
class UpdateCheckResult {
  final AppUpdateInfo? update;
  final bool isUpToDate;
  final String? errorMessage;

  const UpdateCheckResult({
    this.update,
    this.isUpToDate = false,
    this.errorMessage,
  });

  bool get hasUpdate => update != null;
}

/// Сервис проверки обновлений ChefBook из Google Drive (version.json)
class UpdateService {
  static const String currentVersion = '1.4.1';
  static const int currentBuildNumber = 10;
  static const String defaultManifestUrl =
      'https://drive.google.com/uc?export=download&id=1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f';
  static const String defaultDriveFolderUrl =
      'https://drive.google.com/drive/folders/1u3rXcg1AJzakplvBuhr5j613ItZSTlIE';

  final http.Client _client;
  final String installedVersion;
  final int installedBuildNumber;

  UpdateService({
    http.Client? client,
    String currentVersion = UpdateService.currentVersion,
    int currentBuildNumber = UpdateService.currentBuildNumber,
  })  : _client = client ?? http.Client(),
        installedVersion = currentVersion,
        installedBuildNumber = currentBuildNumber;

  /// Проверить наличие новой версии ChefBook
  Future<UpdateCheckResult> checkForUpdate({
    String? customManifestUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    final targetUrl = (customManifestUrl != null &&
            customManifestUrl.trim().isNotEmpty)
        ? customManifestUrl.trim()
        : defaultManifestUrl;

    try {
      final rawJson = await _fetchManifestBody(
        targetUrl,
        useCorsFallback: isWebOverride,
      );
      if (rawJson == null || rawJson.trim().isEmpty) {
        return const UpdateCheckResult(
          errorMessage: 'Empty manifest response',
        );
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult(
          errorMessage: 'Invalid manifest JSON format',
        );
      }

      final info = AppUpdateInfo.fromJson(
        decoded,
        fallbackDriveFolderUrl: defaultDriveFolderUrl,
      );
      if (info.version.isEmpty && info.buildNumber <= 0) {
        return const UpdateCheckResult(
          errorMessage: 'Manifest missing version info',
        );
      }

      final hasNewerBuild = info.buildNumber > installedBuildNumber;
      final hasNewerSemver = info.version.isNotEmpty &&
          compareSemver(info.version, installedVersion) > 0;

      if (hasNewerBuild || hasNewerSemver) {
        return UpdateCheckResult(update: info, isUpToDate: false);
      }

      return const UpdateCheckResult(isUpToDate: true);
    } catch (e) {
      return UpdateCheckResult(errorMessage: e.toString());
    }
  }

  Future<String?> _fetchManifestBody(
    String url, {
    required bool useCorsFallback,
  }) async {
    final candidates = <String>[
      url,
      if (useCorsFallback) ...[
        'https://api.allorigins.win/raw?url=${Uri.encodeComponent(url)}',
        'https://corsproxy.io/?${Uri.encodeComponent(url)}',
      ],
    ];

    Object? lastError;
    for (final candidate in candidates) {
      try {
        final response = await _client
            .get(
              Uri.parse(candidate),
              headers: const {
                'Accept': 'application/json, text/plain, */*',
              },
            )
            .timeout(const Duration(seconds: 12));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
          // Google Drive sometimes returns an HTML virus-scan/confirmation page for large files,
          // so verify the payload actually looks like JSON before accepting.
          if (body.startsWith('{') && body.endsWith('}')) {
            return body;
          }
          lastError = const FormatException('Response is not a JSON object');
        } else {
          lastError = Exception('HTTP ${response.statusCode}');
        }
      } catch (e) {
        lastError = e;
      }
    }

    if (lastError != null) {
      throw lastError;
    }
    return null;
  }

  /// Сравнение версий semver (например, '1.2.0' > '1.1.0' -> > 0)
  static int compareSemver(String a, String b) {
    List<int> parseParts(String v) {
      final clean = v.split('+').first.split('-').first.trim();
      final parts = clean.split('.');
      return [
        for (var i = 0; i < 3; i++)
          i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
      ];
    }

    final pa = parseParts(a);
    final pb = parseParts(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }
}
