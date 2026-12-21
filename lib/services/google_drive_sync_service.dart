import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../data/seed_data.dart';
import '../models/app_settings.dart';
import '../models/backup_payload.dart';
import '../models/category.dart';
import '../models/chef_note.dart';
import '../models/meal_plan_entry.dart';
import '../models/recipe.dart';
import '../models/recipe_book.dart';
import '../models/recipe_tag.dart';
import '../models/shopping_item.dart';
import 'web_google_oauth.dart';

/// Сервис облачной синхронизации Google Drive API v3 REST + LWW слияние с tombstones
class GoogleDriveSyncService {
  static const String backupFileName = 'chefbook_backup.json';
  static const String _driveFileScope =
      'https://www.googleapis.com/auth/drive.file';
  static const String _driveAppDataScope =
      'https://www.googleapis.com/auth/drive.appdata';

  /// Публичный Google OAuth Web Client ID для работы синхронизации в Web и iPhone PWA из коробки
  static const String defaultWebClientId =
      '185835726894-ufnm2i1459vl8jkg00u8ogf9nvcscrfn.apps.googleusercontent.com';

  final http.Client _client;
  GoogleSignIn? _googleSignIn;
  GoogleSignInAccount? _currentUser;
  String? _webAccessToken;
  String? _webUserEmail;

  GoogleDriveSyncService({http.Client? client})
      : _client = client ?? http.Client();

  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null || _webAccessToken != null;

  static String effectiveWebClientId(AppSettings settings) {
    final custom = settings.googleClientIdWeb?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : defaultWebClientId;
  }

  String _scopeFor(AppSettings settings) =>
      settings.googleDriveUseAppData ? _driveAppDataScope : _driveFileScope;

  GoogleSignIn _createSignIn(AppSettings settings) {
    return GoogleSignIn(
      scopes: [_scopeFor(settings)],
      clientId: kIsWeb ? effectiveWebClientId(settings) : null,
    );
  }

  static const String androidPackageId = 'com.chefbook.chef_recipe_box';
  static const String androidReleaseSha1 =
      'BC:A3:6A:C1:6D:99:B8:4E:08:7A:FD:3E:20:EE:0A:A1:97:F5:76:D8';

  Future<String?> _fetchEmailForToken(String accessToken) async {
    try {
      final resp = await _client.get(
        Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final email = decoded['email']?.toString().trim();
          if (email != null && email.isNotEmpty) return email;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Проверяет возврат из Google OAuth Redirect (Web / iPhone PWA) или активный токен в sessionStorage
  Future<({bool success, String? email, bool fromRedirect})>
      completeWebOAuthIfPresent(AppSettings settings) async {
    if (!kIsWeb) {
      return (success: false, email: null, fromRedirect: false);
    }
    final redirectToken = consumeWebOAuthRedirectToken();
    final token = redirectToken ?? _webAccessToken ?? getCachedWebOAuthToken();
    if (token == null || token.isEmpty) {
      return (success: false, email: null, fromRedirect: false);
    }
    _webAccessToken = token;
    _webUserEmail ??=
        await _fetchEmailForToken(token) ?? settings.connectedGoogleEmail;
    return (
      success: true,
      email: _webUserEmail,
      fromRedirect: redirectToken != null,
    );
  }

  /// Вход в Google-аккаунт (Web/iOS PWA: прямой OAuth 2.0 Redirect без попапов и People API; Android/iOS native: GoogleSignIn)
  Future<({bool success, String? email, String message})> signIn(
    AppSettings settings,
  ) async {
    final isEn = settings.isEnglish;
    try {
      if (kIsWeb) {
        final existing = await completeWebOAuthIfPresent(settings);
        if (existing.success && _webAccessToken != null) {
          final emailLabel = existing.email ?? 'Google Drive';
          return (
            success: true,
            email: existing.email,
            message: isEn
                ? 'Connected account: $emailLabel'
                : 'Аккаунт подключён: $emailLabel',
          );
        }

        final started = startWebOAuthRedirect(
          clientId: effectiveWebClientId(settings),
          scope: _scopeFor(settings),
        );
        return (
          success: false,
          email: null,
          message: started
              ? (isEn
                  ? 'Redirecting to Google Sign-In...'
                  : 'Переход на страницу входа Google...')
              : (isEn
                  ? 'Could not start Google Sign-In redirect in this browser.'
                  : 'Не удалось открыть страницу входа Google в этом браузере.'),
        );
      }

      _googleSignIn = _createSignIn(settings);
      final account = await _googleSignIn!.signIn();
      if (account == null) {
        return (
          success: false,
          email: null,
          message: isEn ? 'Sign-in cancelled by user' : 'Вход отменён пользователем',
        );
      }
      _currentUser = account;
      return (
        success: true,
        email: account.email,
        message: isEn
            ? 'Connected account: ${account.email}'
            : 'Аккаунт подключён: ${account.email}',
      );
    } catch (e) {
      final errStr = e.toString();
      final isDeveloperError = errStr.contains('ApiException: 10') ||
          errStr.contains('DEVELOPER_ERROR') ||
          errStr.contains('sign_in_failed');
      if (isDeveloperError) {
        return (
          success: false,
          email: null,
          message: isEn
              ? 'Google Sign-In OAuth (ApiException: 10): register Package ID ($androidPackageId) + Release SHA-1 in Google Cloud Console, or use the instant "Save backup to Google Drive / Files" button above!'
              : 'Google Sign-In OAuth (ApiException: 10): зарегистрируйте Package ID ($androidPackageId) и SHA-1 в Google Cloud Console, или используйте мгновенное «Сохранить базу в Google Диск / Файлы» выше!',
        );
      }
      return (
        success: false,
        email: null,
        message: isEn
            ? 'Google Sign-In is not configured for this build ($e). Configure OAuth in Google Cloud Console or use Google Drive / Files JSON backup above.'
            : 'Google Sign-In не настроен для этой сборки ($e). Настройте OAuth Client ID в Google Cloud Console или используйте файловый бэкап в Google Диск выше.',
      );
    }
  }

  /// Тихое восстановление ранее авторизованной Google-сессии (без всплывающего окна)
  Future<({bool success, String? email})> signInSilently(
    AppSettings settings,
  ) async {
    try {
      if (kIsWeb) {
        final res = await completeWebOAuthIfPresent(settings);
        return (success: res.success, email: res.email);
      }
      _googleSignIn ??= _createSignIn(settings);
      final account = await _googleSignIn!.signInSilently();
      if (account == null) {
        return (success: false, email: null);
      }
      _currentUser = account;
      return (success: true, email: account.email);
    } catch (_) {
      return (success: false, email: null);
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn?.signOut();
    } catch (_) {}
    _currentUser = null;
    _webAccessToken = null;
    _webUserEmail = null;
    clearCachedWebOAuthToken();
  }

  /// Полный цикл синхронизации: Download -> Timestamp LWW Merge -> Upload
  Future<SyncResult> syncWithDrive({
    required ChefBookBackupPayload localPayload,
    required AppSettings settings,
    bool allowInteractiveSignIn = true,
  }) async {
    final now = DateTime.now().toUtc();
    try {
      if (!isSignedIn) {
        final silentRes = await signInSilently(settings);
        if (!silentRes.success || !isSignedIn) {
          if (!allowInteractiveSignIn) {
            return SyncResult(
              success: false,
              message: settings.isEnglish
                  ? 'Google session expired — sign in again to sync'
                  : 'Сессия Google истекла — войдите снова для синхронизации',
              timestamp: now,
            );
          }
          final signInRes = await signIn(settings);
          if (!signInRes.success || !isSignedIn) {
            return SyncResult(
              success: false,
              message: signInRes.message,
              timestamp: now,
            );
          }
        }
      }

      final Map<String, String> authHeaders = _webAccessToken != null
          ? {'Authorization': 'Bearer $_webAccessToken'}
          : await _currentUser!.authHeaders;
      final useAppData = settings.googleDriveUseAppData;

      String? folderId;
      if (!useAppData) {
        folderId = await _findOrCreateFolder(
          folderName: settings.googleDriveFolderName,
          authHeaders: authHeaders,
        );
      }

      // 1. Поиск файла бэкапа в Google Drive
      final existingFileId = await _findBackupFileId(
        folderId: folderId,
        useAppData: useAppData,
        authHeaders: authHeaders,
      );

      // 2. Скачивание и слияние, если файл уже есть в облаке
      ChefBookBackupPayload merged = localPayload;
      if (existingFileId != null) {
        final remotePayload = await _downloadBackup(
          fileId: existingFileId,
          authHeaders: authHeaders,
        );
        if (remotePayload != null) {
          final remoteHasData = remotePayload.recipes.isNotEmpty ||
              remotePayload.notes.isNotEmpty ||
              remotePayload.deletedIds.values.any((m) => m.isNotEmpty);
          if (settings.lastSyncAt == null &&
              remoteHasData &&
              ChefSeedData.isUntouchedSeedPayload(localPayload)) {
            merged = ChefBookBackupPayload(
              schemaVersion: localPayload.schemaVersion,
              exportedAt: now,
              appVersion: localPayload.appVersion,
              recipes: remotePayload.recipes,
              books: remotePayload.books,
              categories: remotePayload.categories,
              tags: remotePayload.tags,
              shoppingItems: remotePayload.shoppingItems,
              mealPlanEntries: remotePayload.mealPlanEntries,
              notes: remotePayload.notes,
              deletedIds: remotePayload.deletedIds,
              safeSettings:
                  remotePayload.safeSettings ?? localPayload.safeSettings,
            );
          } else {
            merged = mergePayloads(local: localPayload, remote: remotePayload);
          }
        }
      }

      // 3. Загрузка объединённого снапшота обратно в Google Drive
      final uploadRes = await _uploadBackup(
        payload: merged,
        existingFileId: existingFileId,
        folderId: folderId,
        useAppData: useAppData,
        authHeaders: authHeaders,
      );

      if (!uploadRes.ok) {
        final detail = uploadRes.error;
        return SyncResult(
          success: false,
          message: detail != null && detail.isNotEmpty
              ? 'Не удалось загрузить файл бэкапа на Google Диск ($detail)'
              : 'Не удалось загрузить файл бэкапа на Google Диск',
          timestamp: now,
        );
      }

      return SyncResult(
        success: true,
        message: settings.isEnglish
            ? 'Synced: ${merged.recipes.length} recipes, ${merged.notes.length} notes'
            : 'Синхронизировано: ${merged.recipes.length} рец., ${merged.notes.length} заметок',
        recipesMerged: merged.recipes.length,
        notesMerged: merged.notes.length,
        timestamp: now,
        mergedPayload: merged,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Ошибка синхронизации Google Диска: $e',
        timestamp: now,
      );
    }
  }

  /// Чистый детерминированный алгоритм LWW-слияния с поддержкой удалений (tombstones)
  static ChefBookBackupPayload mergePayloads({
    required ChefBookBackupPayload local,
    required ChefBookBackupPayload remote,
  }) {
    final mergedDeleted = _mergeDeletedMaps(local.deletedIds, remote.deletedIds);
    final remoteIsNewer = remote.exportedAt.isAfter(local.exportedAt);

    // 1. Рецепты (Last-Write-Wins по updatedAt + проверка tombstones)
    final recipeTombstones = mergedDeleted['recipes'] ?? const {};
    final mergedRecipesMap = <String, Recipe>{};
    for (final r in local.recipes) {
      mergedRecipesMap[r.id] = r;
    }
    for (final r in remote.recipes) {
      final existing = mergedRecipesMap[r.id];
      if (existing == null || r.updatedAt.isAfter(existing.updatedAt)) {
        mergedRecipesMap[r.id] = r;
      }
    }
    mergedRecipesMap.removeWhere((id, recipe) {
      final deletedIso = recipeTombstones[id];
      if (deletedIso == null) return false;
      final deletedAt = DateTime.tryParse(deletedIso)?.toUtc();
      return deletedAt != null && !recipe.updatedAt.isAfter(deletedAt);
    });

    // 2. Заметки (Last-Write-Wins по updatedAt + проверка tombstones)
    final noteTombstones = mergedDeleted['notes'] ?? const {};
    final mergedNotesMap = <String, ChefNote>{};
    for (final n in local.notes) {
      mergedNotesMap[n.id] = n;
    }
    for (final n in remote.notes) {
      final existing = mergedNotesMap[n.id];
      if (existing == null || n.updatedAt.isAfter(existing.updatedAt)) {
        mergedNotesMap[n.id] = n;
      }
    }
    mergedNotesMap.removeWhere((id, note) {
      final deletedIso = noteTombstones[id];
      if (deletedIso == null) return false;
      final deletedAt = DateTime.tryParse(deletedIso)?.toUtc();
      return deletedAt != null && !note.updatedAt.isAfter(deletedAt);
    });

    // 2.5. Книги / Кухни (Last-Write-Wins по updatedAt + проверка tombstones)
    final bookTombstones = mergedDeleted['books'] ?? const {};
    final mergedBooksMap = <String, RecipeBook>{};
    for (final b in local.books) {
      mergedBooksMap[b.id] = b;
    }
    for (final b in remote.books) {
      final existing = mergedBooksMap[b.id];
      if (existing == null || b.updatedAt.isAfter(existing.updatedAt)) {
        mergedBooksMap[b.id] = b;
      }
    }
    mergedBooksMap.removeWhere((id, book) {
      if (book.isSystem) return false;
      final deletedIso = bookTombstones[id];
      if (deletedIso == null) return false;
      final deletedAt = DateTime.tryParse(deletedIso)?.toUtc();
      return deletedAt != null && !book.updatedAt.isAfter(deletedAt);
    });

    // 3. Категории, Теги, Список покупок, Календарь
    final mergedCategories = _mergeById<Category>(
      local: local.categories,
      remote: remote.categories,
      idOf: (e) => e.id,
      tombstones: mergedDeleted['categories'] ?? const {},
      preferRemote: remoteIsNewer,
    );

    final mergedTags = _mergeById<RecipeTag>(
      local: local.tags,
      remote: remote.tags,
      idOf: (e) => e.id,
      tombstones: mergedDeleted['tags'] ?? const {},
      preferRemote: remoteIsNewer,
    );

    final mergedShopping = _mergeById<ShoppingItem>(
      local: local.shoppingItems,
      remote: remote.shoppingItems,
      idOf: (e) => e.id,
      tombstones: mergedDeleted['shopping'] ?? const {},
      preferRemote: remoteIsNewer,
    );

    final mergedMealPlan = _mergeById<MealPlanEntry>(
      local: local.mealPlanEntries,
      remote: remote.mealPlanEntries,
      idOf: (e) => e.id,
      tombstones: mergedDeleted['mealPlan'] ?? const {},
      preferRemote: remoteIsNewer,
    );

    return ChefBookBackupPayload(
      schemaVersion: local.schemaVersion,
      exportedAt: DateTime.now().toUtc(),
      appVersion: local.appVersion,
      recipes: mergedRecipesMap.values.toList(),
      books: mergedBooksMap.values.toList(),
      categories: mergedCategories,
      tags: mergedTags,
      shoppingItems: mergedShopping,
      mealPlanEntries: mergedMealPlan,
      notes: mergedNotesMap.values.toList(),
      deletedIds: mergedDeleted,
      safeSettings: remoteIsNewer
          ? (remote.safeSettings ?? local.safeSettings)
          : (local.safeSettings ?? remote.safeSettings),
    );
  }

  static Map<String, Map<String, String>> _mergeDeletedMaps(
    Map<String, Map<String, String>> a,
    Map<String, Map<String, String>> b,
  ) {
    final result = <String, Map<String, String>>{};
    for (final bucket in {...a.keys, ...b.keys}) {
      final mapA = a[bucket] ?? const {};
      final mapB = b[bucket] ?? const {};
      final merged = <String, String>{...mapA};
      for (final entry in mapB.entries) {
        final existingIso = merged[entry.key];
        if (existingIso == null) {
          merged[entry.key] = entry.value;
        } else {
          final dtA = DateTime.tryParse(existingIso)?.toUtc();
          final dtB = DateTime.tryParse(entry.value)?.toUtc();
          if (dtB != null && (dtA == null || dtB.isAfter(dtA))) {
            merged[entry.key] = entry.value;
          }
        }
      }
      result[bucket] = merged;
    }
    return result;
  }

  static List<T> _mergeById<T>({
    required List<T> local,
    required List<T> remote,
    required String Function(T) idOf,
    required Map<String, String> tombstones,
    required bool preferRemote,
  }) {
    final map = <String, T>{};
    final first = preferRemote ? local : remote;
    final second = preferRemote ? remote : local;
    for (final item in first) {
      map[idOf(item)] = item;
    }
    for (final item in second) {
      map[idOf(item)] = item;
    }
    map.removeWhere((id, _) => tombstones.containsKey(id));
    return map.values.toList();
  }

  Future<String?> _findOrCreateFolder({
    required String folderName,
    required Map<String, String> authHeaders,
  }) async {
    final q = Uri.encodeQueryComponent(
      "name='$folderName' and mimeType='application/vnd.google-apps.folder' and trashed=false",
    );
    final listUri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files?q=$q&fields=files(id,name)',
    );
    final resp = await _client.get(listUri, headers: authHeaders);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final files = data['files'] as List<dynamic>?;
      if (files != null && files.isNotEmpty) {
        return files.first['id']?.toString();
      }
    }

    final createResp = await _client.post(
      Uri.parse('https://www.googleapis.com/drive/v3/files'),
      headers: {
        ...authHeaders,
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode({
        'name': folderName,
        'mimeType': 'application/vnd.google-apps.folder',
      }),
    );
    if (createResp.statusCode >= 200 && createResp.statusCode < 300) {
      final created = jsonDecode(createResp.body) as Map<String, dynamic>;
      return created['id']?.toString();
    }
    return null;
  }

  Future<String?> _findBackupFileId({
    required String? folderId,
    required bool useAppData,
    required Map<String, String> authHeaders,
  }) async {
    final parentClause = useAppData
        ? "'appDataFolder' in parents"
        : (folderId != null ? "'$folderId' in parents" : '');
    final q = Uri.encodeQueryComponent(
      "name='$backupFileName'${parentClause.isNotEmpty ? ' and $parentClause' : ''} and trashed=false",
    );
    final spaces = useAppData ? '&spaces=appDataFolder' : '';
    final uri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files?q=$q$spaces&fields=files(id,name,modifiedTime)',
    );
    final resp = await _client.get(uri, headers: authHeaders);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final files = data['files'] as List<dynamic>?;
      if (files != null && files.isNotEmpty) {
        return files.first['id']?.toString();
      }
    }
    return null;
  }

  Future<ChefBookBackupPayload?> _downloadBackup({
    required String fileId,
    required Map<String, String> authHeaders,
  }) async {
    final uri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files/$fileId?alt=media',
    );
    final resp = await _client.get(uri, headers: authHeaders);
    if (resp.statusCode == 200 && resp.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        return ChefBookBackupPayload.fromJson(decoded);
      } catch (_) {}
    }
    return null;
  }

  Future<({bool ok, String? error})> _uploadBackup({
    required ChefBookBackupPayload payload,
    required String? existingFileId,
    required String? folderId,
    required bool useAppData,
    required Map<String, String> authHeaders,
  }) async {
    const boundary = 'chefbook_drive_boundary_2026';
    final parents = useAppData
        ? const ['appDataFolder']
        : (folderId != null ? [folderId] : const <String>[]);
    final metadata = <String, dynamic>{
      'name': backupFileName,
      'mimeType': 'application/json',
      if (existingFileId == null && parents.isNotEmpty) 'parents': parents,
    };

    final jsonBody = jsonEncode(payload.toJson());
    final multipartBody =
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '${jsonEncode(metadata)}\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$jsonBody\r\n'
        '--$boundary--';

    final headers = {
      ...authHeaders,
      'Content-Type': 'multipart/related; boundary=$boundary',
    };

    final http.Response resp;
    if (existingFileId != null) {
      resp = await _client.patch(
        Uri.parse(
          'https://www.googleapis.com/upload/drive/v3/files/$existingFileId?uploadType=multipart',
        ),
        headers: headers,
        body: utf8.encode(multipartBody),
      );
    } else {
      resp = await _client.post(
        Uri.parse(
          'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
        ),
        headers: headers,
        body: utf8.encode(multipartBody),
      );
    }
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return (ok: true, error: null);
    }
    final detail = extractDriveErrorMessage(
      utf8.decode(resp.bodyBytes, allowMalformed: true),
    );
    return (
      ok: false,
      error: detail != null
          ? 'HTTP ${resp.statusCode}: $detail'
          : 'HTTP ${resp.statusCode}',
    );
  }

  /// Извлечь понятное сообщение об ошибке из JSON-ответа Google Drive API
  static String? extractDriveErrorMessage(String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map && decoded['error'] is Map) {
        final err = decoded['error'] as Map;
        final msg = err['message']?.toString().trim();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return null;
  }
}
