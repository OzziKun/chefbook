import 'package:material_ui/material_ui.dart';

enum AppThemeMode {
  dark('Тёмная'),
  light('Светлая'),
  system('Система');

  const AppThemeMode(this.label);
  final String label;

  ThemeMode toFlutterThemeMode() {
    switch (this) {
      case AppThemeMode.dark:
        return ThemeMode.dark;
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }

  static AppThemeMode fromString(String? value) {
    return AppThemeMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AppThemeMode.dark,
    );
  }
}

enum AiProvider {
  gemini('Google Gemini'),
  openai('OpenAI');

  const AiProvider(this.label);
  final String label;

  String get defaultModel =>
      this == AiProvider.gemini ? 'gemini-3.5-flash-lite' : 'gpt-4o-mini';

  static AiProvider fromString(String? value) {
    return AiProvider.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AiProvider.gemini,
    );
  }
}

enum RecipeViewMode {
  grid,
  list,
  compact;

  RecipeViewMode get next => switch (this) {
        RecipeViewMode.grid => RecipeViewMode.list,
        RecipeViewMode.list => RecipeViewMode.compact,
        RecipeViewMode.compact => RecipeViewMode.grid,
      };

  static RecipeViewMode fromString(String? value, {bool fallbackGrid = true}) {
    final normalized = (value ?? '').trim().toLowerCase();
    for (final mode in RecipeViewMode.values) {
      if (mode.name == normalized) return mode;
    }
    return fallbackGrid ? RecipeViewMode.grid : RecipeViewMode.list;
  }
}

enum MeasurementSystem {
  metric,
  imperial;

  bool get isImperial => this == MeasurementSystem.imperial;

  static MeasurementSystem fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return normalized == 'imperial'
        ? MeasurementSystem.imperial
        : MeasurementSystem.metric;
  }
}

enum HomeFeedMode {
  favorites,
  allActive,
  recent;

  static HomeFeedMode fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    for (final m in HomeFeedMode.values) {
      if (m.name.toLowerCase() == normalized) return m;
    }
    return HomeFeedMode.favorites;
  }
}

enum VoiceRecognitionMode {
  deviceFree,
  aiPro;

  bool get isAiPro => this == VoiceRecognitionMode.aiPro;

  static VoiceRecognitionMode fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return normalized == 'aipro' || normalized == 'ai_pro'
        ? VoiceRecognitionMode.aiPro
        : VoiceRecognitionMode.deviceFree;
  }
}

/// Настройки приложения ChefBook
class AppSettings {
  static const String cookingModePro = 'pro';
  static const String cookingModeHome = 'home';

  static const String storageLocal = 'local';
  static const String storageGoogleDrive = 'google_drive';
  static const String storageICloud = 'icloud';

  static const String defaultSearchProxyUrl =
      'https://chefbook-search-proxy.ozzi181.workers.dev';
  static const int defaultFreeAiCredits = 5;
  static const String builtInAiClientTag = 'chefbook-v2-beta';
  static const String builtInAiAppVersion = '2.0.2';

  final AppThemeMode themeMode;
  final String localeCode; // 'ru' | 'en'
  final AiProvider aiProvider;
  final String aiApiKey;
  final String aiModel;
  final bool autoTranslateImports;
  final bool autoCalculateNutritionWithAi;
  final String googleDriveFolderName;
  final bool googleDriveUseAppData;
  final String? googleClientIdWeb;
  final String? connectedGoogleEmail;
  final DateTime? lastSyncAt;
  final String? lastSyncStatus;
  final bool defaultGridView;
  final RecipeViewMode recipeViewMode;
  final MeasurementSystem measurementSystem;
  final HomeFeedMode homeFeedMode;
  final VoiceRecognitionMode voiceRecognitionMode;
  final String chefName;
  final DateTime? settingsUpdatedAt;
  final bool cookModeKeepScreenOn;
  final bool autoSyncOnChanges;
  final String? customUpdateManifestUrl;
  final bool autoCheckUpdates;
  final bool hasCompletedOnboarding;
  final String cookingMode; // 'pro' | 'home'
  final String storagePreference; // 'local' | 'google_drive' | 'icloud'
  final bool developerModeEnabled;
  final String? searchProxyUrl;
  final int freeAiCreditsRemaining;
  final bool isChefBookPro;

  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.localeCode = 'en',
    this.aiProvider = AiProvider.gemini,
    this.aiApiKey = '',
    this.aiModel = 'gemini-3.5-flash-lite',
    this.autoTranslateImports = false,
    this.autoCalculateNutritionWithAi = false,
    this.googleDriveFolderName = 'ChefBook',
    this.googleDriveUseAppData = false,
    this.googleClientIdWeb,
    this.connectedGoogleEmail,
    this.lastSyncAt,
    this.lastSyncStatus,
    this.defaultGridView = true,
    RecipeViewMode? recipeViewMode,
    this.measurementSystem = MeasurementSystem.metric,
    this.homeFeedMode = HomeFeedMode.favorites,
    this.voiceRecognitionMode = VoiceRecognitionMode.deviceFree,
    this.chefName = '',
    this.settingsUpdatedAt,
    this.cookModeKeepScreenOn = true,
    this.autoSyncOnChanges = true,
    this.customUpdateManifestUrl,
    this.autoCheckUpdates = true,
    this.hasCompletedOnboarding = false,
    this.cookingMode = cookingModeHome,
    this.storagePreference = storageLocal,
    this.developerModeEnabled = false,
    this.searchProxyUrl = defaultSearchProxyUrl,
    this.freeAiCreditsRemaining = defaultFreeAiCredits,
    this.isChefBookPro = false,
  }) : recipeViewMode = recipeViewMode ??
            (defaultGridView ? RecipeViewMode.grid : RecipeViewMode.list);

  bool get hasAiKey => aiApiKey.trim().isNotEmpty;
  bool get hasProAiAccess => hasAiKey || isChefBookPro;
  bool get hasAiAccessOrTrial => hasProAiAccess || freeAiCreditsRemaining > 0;
  bool get hasSearchProxy =>
      searchProxyUrl != null && searchProxyUrl!.trim().isNotEmpty;
  bool get canUseBuiltInAiProxy =>
      !hasAiKey && hasSearchProxy && (isChefBookPro || freeAiCreditsRemaining > 0);
  bool get hasEffectiveAiAccess => hasAiKey || canUseBuiltInAiProxy;
  bool get isUsingTrialAiCredits => !hasAiKey && !isChefBookPro;
  bool get isEnglish => localeCode == 'en';
  bool get isProMode => cookingMode != cookingModeHome;
  bool get isHomeMode => cookingMode == cookingModeHome;

  static String normalizeLocaleCode(String? raw) {
    final code = (raw ?? 'en').trim().toLowerCase();
    return code == 'ru' ? 'ru' : 'en';
  }

  /// Определить стартовый язык по коду языка ОС:
  /// RU для русского, украинского, белорусского, казахского; EN по умолчанию для всех остальных.
  static String detectLocaleForLanguageCode(String? languageCode) {
    final code = (languageCode ?? '').trim().toLowerCase();
    if (code.isEmpty) return 'en';
    const ruFamily = {'ru', 'uk', 'be', 'kk'};
    return ruFamily.contains(code) ? 'ru' : 'en';
  }

  static String normalizeCookingMode(String? raw) {
    final mode = (raw ?? '').trim().toLowerCase();
    return mode == cookingModePro ? cookingModePro : cookingModeHome;
  }

  static String normalizeStoragePreference(String? raw) {
    final pref = (raw ?? storageLocal).trim().toLowerCase();
    if (pref == storageGoogleDrive || pref == storageICloud) return pref;
    return storageLocal;
  }

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? localeCode,
    AiProvider? aiProvider,
    String? aiApiKey,
    String? aiModel,
    bool? autoTranslateImports,
    bool? autoCalculateNutritionWithAi,
    String? googleDriveFolderName,
    bool? googleDriveUseAppData,
    String? googleClientIdWeb,
    bool clearGoogleClientIdWeb = false,
    String? connectedGoogleEmail,
    bool clearConnectedGoogleEmail = false,
    DateTime? lastSyncAt,
    String? lastSyncStatus,
    bool? defaultGridView,
    RecipeViewMode? recipeViewMode,
    MeasurementSystem? measurementSystem,
    HomeFeedMode? homeFeedMode,
    VoiceRecognitionMode? voiceRecognitionMode,
    String? chefName,
    DateTime? settingsUpdatedAt,
    bool? cookModeKeepScreenOn,
    bool? autoSyncOnChanges,
    String? customUpdateManifestUrl,
    bool clearCustomUpdateManifestUrl = false,
    bool? autoCheckUpdates,
    bool? hasCompletedOnboarding,
    String? cookingMode,
    String? storagePreference,
    bool? developerModeEnabled,
    String? searchProxyUrl,
    bool clearSearchProxyUrl = false,
    int? freeAiCreditsRemaining,
    bool? isChefBookPro,
  }) {
    final nextViewMode = recipeViewMode ??
        (defaultGridView != null
            ? (defaultGridView ? RecipeViewMode.grid : RecipeViewMode.list)
            : this.recipeViewMode);
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      localeCode: localeCode != null
          ? normalizeLocaleCode(localeCode)
          : this.localeCode,
      aiProvider: aiProvider ?? this.aiProvider,
      aiApiKey: aiApiKey ?? this.aiApiKey,
      aiModel: aiModel ?? this.aiModel,
      autoTranslateImports: autoTranslateImports ?? this.autoTranslateImports,
      autoCalculateNutritionWithAi:
          autoCalculateNutritionWithAi ?? this.autoCalculateNutritionWithAi,
      googleDriveFolderName:
          googleDriveFolderName ?? this.googleDriveFolderName,
      googleDriveUseAppData:
          googleDriveUseAppData ?? this.googleDriveUseAppData,
      googleClientIdWeb: clearGoogleClientIdWeb
          ? null
          : (googleClientIdWeb ?? this.googleClientIdWeb),
      connectedGoogleEmail: clearConnectedGoogleEmail
          ? null
          : (connectedGoogleEmail ?? this.connectedGoogleEmail),
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastSyncStatus: lastSyncStatus ?? this.lastSyncStatus,
      defaultGridView: nextViewMode == RecipeViewMode.grid,
      recipeViewMode: nextViewMode,
      measurementSystem: measurementSystem ?? this.measurementSystem,
      homeFeedMode: homeFeedMode ?? this.homeFeedMode,
      voiceRecognitionMode: voiceRecognitionMode ?? this.voiceRecognitionMode,
      chefName: chefName ?? this.chefName,
      settingsUpdatedAt: settingsUpdatedAt ?? this.settingsUpdatedAt,
      cookModeKeepScreenOn: cookModeKeepScreenOn ?? this.cookModeKeepScreenOn,
      autoSyncOnChanges: autoSyncOnChanges ?? this.autoSyncOnChanges,
      customUpdateManifestUrl: clearCustomUpdateManifestUrl
          ? null
          : (customUpdateManifestUrl ?? this.customUpdateManifestUrl),
      autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      cookingMode: cookingMode != null
          ? normalizeCookingMode(cookingMode)
          : this.cookingMode,
      storagePreference: storagePreference != null
          ? normalizeStoragePreference(storagePreference)
          : this.storagePreference,
      developerModeEnabled: developerModeEnabled ?? this.developerModeEnabled,
      searchProxyUrl: clearSearchProxyUrl
          ? null
          : (searchProxyUrl ?? this.searchProxyUrl),
      freeAiCreditsRemaining:
          freeAiCreditsRemaining ?? this.freeAiCreditsRemaining,
      isChefBookPro: isChefBookPro ?? this.isChefBookPro,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'localeCode': localeCode,
        'aiProvider': aiProvider.name,
        'aiApiKey': aiApiKey,
        'aiModel': aiModel,
        'autoTranslateImports': autoTranslateImports,
        'autoCalculateNutritionWithAi': autoCalculateNutritionWithAi,
        'googleDriveFolderName': googleDriveFolderName,
        'googleDriveUseAppData': googleDriveUseAppData,
        if (googleClientIdWeb != null) 'googleClientIdWeb': googleClientIdWeb,
        if (connectedGoogleEmail != null)
          'connectedGoogleEmail': connectedGoogleEmail,
        if (lastSyncAt != null)
          'lastSyncAt': lastSyncAt!.toUtc().toIso8601String(),
        if (lastSyncStatus != null) 'lastSyncStatus': lastSyncStatus,
        'defaultGridView': recipeViewMode == RecipeViewMode.grid,
        'recipeViewMode': recipeViewMode.name,
        'measurementSystem': measurementSystem.name,
        'homeFeedMode': homeFeedMode.name,
        'voiceRecognitionMode': voiceRecognitionMode.name,
        if (chefName.isNotEmpty) 'chefName': chefName,
        if (settingsUpdatedAt != null)
          'settingsUpdatedAt': settingsUpdatedAt!.toUtc().toIso8601String(),
        'cookModeKeepScreenOn': cookModeKeepScreenOn,
        'autoSyncOnChanges': autoSyncOnChanges,
        if (customUpdateManifestUrl != null)
          'customUpdateManifestUrl': customUpdateManifestUrl,
        'autoCheckUpdates': autoCheckUpdates,
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'cookingMode': cookingMode,
        'storagePreference': storagePreference,
        'developerModeEnabled': developerModeEnabled,
        if (searchProxyUrl != null) 'searchProxyUrl': searchProxyUrl,
        'freeAiCreditsRemaining': freeAiCreditsRemaining,
        'isChefBookPro': isChefBookPro,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final provider = AiProvider.fromString(json['aiProvider']?.toString());
    final connectedEmail = json['connectedGoogleEmail']?.toString();
    final rawStorage = json['storagePreference']?.toString();
    var aiModel = json['aiModel']?.toString() ?? provider.defaultModel;
    if (provider == AiProvider.gemini && aiModel.trim() == 'gemini-2.5-flash') {
      aiModel = provider.defaultModel;
    }
    final hasProxyField = json.containsKey('searchProxyUrl');
    final rawProxy = json['searchProxyUrl']?.toString();
    final fallbackGrid = json['defaultGridView'] != false;
    final parsedViewMode = RecipeViewMode.fromString(
      json['recipeViewMode']?.toString(),
      fallbackGrid: fallbackGrid,
    );
    final rawCredits = json['freeAiCreditsRemaining'];
    final parsedCredits = rawCredits is num ? rawCredits.toInt().clamp(0, 999) : 5;
    return AppSettings(
      themeMode: AppThemeMode.fromString(json['themeMode']?.toString()),
      localeCode: normalizeLocaleCode(json['localeCode']?.toString()),
      aiProvider: provider,
      aiApiKey: json['aiApiKey']?.toString() ?? '',
      aiModel: aiModel,
      autoTranslateImports: json['autoTranslateImports'] == true,
      autoCalculateNutritionWithAi:
          json['autoCalculateNutritionWithAi'] == true,
      googleDriveFolderName:
          json['googleDriveFolderName']?.toString() ?? 'ChefBook',
      googleDriveUseAppData: json['googleDriveUseAppData'] == true,
      googleClientIdWeb: json['googleClientIdWeb']?.toString(),
      connectedGoogleEmail: connectedEmail,
      lastSyncAt:
          DateTime.tryParse(json['lastSyncAt']?.toString() ?? '')?.toUtc(),
      lastSyncStatus: json['lastSyncStatus']?.toString(),
      defaultGridView: parsedViewMode == RecipeViewMode.grid,
      recipeViewMode: parsedViewMode,
      measurementSystem: MeasurementSystem.fromString(
        json['measurementSystem']?.toString(),
      ),
      homeFeedMode: HomeFeedMode.fromString(json['homeFeedMode']?.toString()),
      voiceRecognitionMode: VoiceRecognitionMode.fromString(
        json['voiceRecognitionMode']?.toString(),
      ),
      chefName: json['chefName']?.toString() ?? '',
      settingsUpdatedAt: DateTime.tryParse(
        json['settingsUpdatedAt']?.toString() ?? '',
      )?.toUtc(),
      cookModeKeepScreenOn: json['cookModeKeepScreenOn'] != false,
      autoSyncOnChanges: json['autoSyncOnChanges'] == true,
      customUpdateManifestUrl: json['customUpdateManifestUrl']?.toString(),
      autoCheckUpdates: json['autoCheckUpdates'] != false,
      hasCompletedOnboarding: json['hasCompletedOnboarding'] == true,
      cookingMode: normalizeCookingMode(json['cookingMode']?.toString()),
      storagePreference: rawStorage != null
          ? normalizeStoragePreference(rawStorage)
          : (connectedEmail != null ? storageGoogleDrive : storageLocal),
      developerModeEnabled: json['developerModeEnabled'] == true,
      searchProxyUrl: hasProxyField ? rawProxy : defaultSearchProxyUrl,
      freeAiCreditsRemaining: parsedCredits,
      isChefBookPro: json['isChefBookPro'] == true,
    );
  }
}
