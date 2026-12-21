import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../providers/app_provider.dart';
import '../services/google_drive_sync_service.dart';
import '../services/update_service.dart';
import '../theme/chef_theme.dart';
import '../widgets/update_dialog.dart';
import 'categories_tags_screen.dart';
import 'nutrition_db_screen.dart';
import 'onboarding_screen.dart';
import 'sync_screen.dart';

/// Чистый 3-слойный экран настроек ChefBook:
/// 1. Основные (Язык, Тема, Стиль готовки, Облако и бэкап, Обновления, Повторить знакомство)
/// 2. Расширенные (Автоперевод, Категории и метки, Справочник продуктов БЖУ, Свой AI-ключ BYOK, Сброс демо)
/// 3. О приложении + скрытый режим «Для разработчиков» (7 тапов по версии приложения)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _clientIdCtrl;
  late final TextEditingController _folderCtrl;
  late final TextEditingController _manifestUrlCtrl;
  late final TextEditingController _searchProxyCtrl;

  bool _obscureKey = true;
  bool _testingAi = false;
  bool _testingVoicePro = false;
  String? _voiceProTestResult;
  bool? _voiceProTestOk;
  bool _testingProxy = false;
  int _versionTapCount = 0;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppProvider>().settings;
    _apiKeyCtrl = TextEditingController(text: s.aiApiKey);
    _modelCtrl = TextEditingController(text: s.aiModel);
    _clientIdCtrl = TextEditingController(text: s.googleClientIdWeb ?? '');
    _folderCtrl = TextEditingController(text: s.googleDriveFolderName);
    _manifestUrlCtrl =
        TextEditingController(text: s.customUpdateManifestUrl ?? '');
    _searchProxyCtrl = TextEditingController(text: s.searchProxyUrl ?? '');
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _clientIdCtrl.dispose();
    _folderCtrl.dispose();
    _manifestUrlCtrl.dispose();
    _searchProxyCtrl.dispose();
    super.dispose();
  }

  Future<void> _onVersionTap(AppProvider provider, AppStrings s) async {
    _versionTapCount++;
    final remaining = 7 - _versionTapCount;
    if (remaining <= 0) {
      _versionTapCount = 0;
      final next = !provider.settings.developerModeEnabled;
      await provider.setDeveloperModeEnabled(next);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(next ? s.devModeEnabledMsg : s.devModeDisabledMsg),
        ),
      );
    } else if (_versionTapCount >= 3) {
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 900),
          content: Text(s.devModeTapCountdown(remaining)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final settings = provider.settings;
    final s = AppStrings.forCode(settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final hasUpdate = provider.availableUpdate != null;

    final storageLabel = switch (settings.storagePreference) {
      AppSettings.storageGoogleDrive => settings.connectedGoogleEmail != null
          ? '${s.storageGoogleDriveTitle} · ${settings.connectedGoogleEmail}'
          : s.storageGoogleDriveTitle,
      AppSettings.storageICloud => s.storageICloudTitle,
      _ => s.storageLocalTitle,
    };

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 64),
            children: [
              // ==================== СЛОЙ 1: ОСНОВНЫЕ ====================
              _SectionHeader(s.settingsGeneralHeader),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.language,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: 'ru',
                              icon: Icon(Icons.translate_rounded, size: 17),
                              label: Text('Русский (RU)'),
                            ),
                            ButtonSegment(
                              value: 'en',
                              icon: Icon(Icons.language_rounded, size: 17),
                              label: Text('English (EN)'),
                            ),
                          ],
                          selected: {settings.localeCode},
                          onSelectionChanged: (set) {
                            provider.setLocaleCode(set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.themeTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<AppThemeMode>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: AppThemeMode.system,
                              icon: const Icon(
                                Icons.brightness_auto_rounded,
                                size: 17,
                              ),
                              label: Text(s.themeModeLabel(AppThemeMode.system)),
                            ),
                            ButtonSegment(
                              value: AppThemeMode.dark,
                              icon: const Icon(Icons.dark_mode_rounded, size: 17),
                              label: Text(s.themeModeLabel(AppThemeMode.dark)),
                            ),
                            ButtonSegment(
                              value: AppThemeMode.light,
                              icon: const Icon(Icons.light_mode_rounded, size: 17),
                              label: Text(s.themeModeLabel(AppThemeMode.light)),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (set) {
                            provider.updateSettings(
                              settings.copyWith(themeMode: set.first),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.cookingStyleLabel,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: AppSettings.cookingModePro,
                              icon: const Icon(
                                Icons.restaurant_menu_rounded,
                                size: 17,
                              ),
                              label: Text(s.cookingModeProTitle),
                            ),
                            ButtonSegment(
                              value: AppSettings.cookingModeHome,
                              icon: const Icon(Icons.home_outlined, size: 17),
                              label: Text(s.cookingModeHomeTitle),
                            ),
                          ],
                          selected: {settings.cookingMode},
                          onSelectionChanged: (set) {
                            provider.setCookingMode(set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.recipeViewModeTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<RecipeViewMode>(
                          segments: [
                            ButtonSegment(
                              value: RecipeViewMode.grid,
                              icon: const Icon(Icons.grid_view_rounded, size: 16),
                              label: Text(s.viewModeGrid),
                            ),
                            ButtonSegment(
                              value: RecipeViewMode.list,
                              icon: const Icon(Icons.view_list_rounded, size: 16),
                              label: Text(s.viewModeList),
                            ),
                            ButtonSegment(
                              value: RecipeViewMode.compact,
                              icon: const Icon(Icons.view_headline_rounded, size: 16),
                              label: Text(s.viewModeCompact),
                            ),
                          ],
                          selected: {settings.recipeViewMode},
                          onSelectionChanged: (set) {
                            provider.setRecipeViewMode(set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.measurementSystemTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<MeasurementSystem>(
                          segments: [
                            ButtonSegment(
                              value: MeasurementSystem.metric,
                              icon: const Icon(Icons.scale_rounded, size: 16),
                              label: Text(s.metricLabel),
                            ),
                            ButtonSegment(
                              value: MeasurementSystem.imperial,
                              icon: const Icon(Icons.local_cafe_outlined, size: 16),
                              label: Text(s.imperialLabel),
                            ),
                          ],
                          selected: {settings.measurementSystem},
                          onSelectionChanged: (set) {
                            provider.setMeasurementSystem(set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.homeFeedSettingTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.homeFeedSettingSubtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<HomeFeedMode>(
                          segments: [
                            ButtonSegment(
                              value: HomeFeedMode.favorites,
                              icon: const Icon(Icons.favorite_rounded, size: 15),
                              label: Text(s.homeFeedFavorites),
                            ),
                            ButtonSegment(
                              value: HomeFeedMode.allActive,
                              label: Text(s.homeFeedAllActive),
                            ),
                            ButtonSegment(
                              value: HomeFeedMode.recent,
                              label: Text(s.homeFeedRecent),
                            ),
                          ],
                          selected: {settings.homeFeedMode},
                          onSelectionChanged: (set) {
                            provider.setHomeFeedMode(set.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.badge_outlined, color: cs.primary),
                      title: Text(s.chefNameTitle),
                      subtitle: Text(
                        provider.effectiveChefName.isNotEmpty
                            ? provider.effectiveChefName
                            : s.chefNameSubtitle,
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 19),
                      onTap: () => _showChefNameDialog(context, provider, s),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.cloud_done_outlined,
                        color: settings.connectedGoogleEmail != null
                            ? cs.secondary
                            : cs.primary,
                      ),
                      title: Text(s.cloudAndBackupTitle),
                      subtitle: Text(storageLabel),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SyncScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Badge(
                        isLabelVisible: hasUpdate,
                        backgroundColor: cs.primary,
                        smallSize: 9,
                        child: Icon(
                          Icons.system_update_rounded,
                          color: hasUpdate ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                      title: Text(s.checkForUpdates),
                      subtitle: Text(
                        hasUpdate
                            ? '${s.updateAvailableBadge} v${provider.availableUpdate!.version}'
                            : 'ChefBook v${UpdateService.currentVersion}',
                        style: TextStyle(
                          color: hasUpdate ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                      trailing: provider.isCheckingUpdate
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        if (provider.availableUpdate != null) {
                          await UpdateDialog.show(
                            context,
                            provider.availableUpdate!,
                          );
                          return;
                        }
                        final update = await provider.checkForUpdates();
                        if (!context.mounted) return;
                        if (update != null) {
                          await UpdateDialog.show(context, update);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                provider.updateStatusMessage ??
                                    s.upToDateMessage,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.waving_hand_outlined),
                      title: Text(s.replayOnboardingTitle),
                      subtitle: Text(s.replayOnboardingSubtitle),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const OnboardingScreen(isReplay: true),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ==================== СЛОЙ 2: РАСШИРЕННЫЕ ====================
              _SectionHeader(s.settingsAdvancedHeader),
              _buildVoiceSettingsCard(context, provider, settings, s),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.g_translate_rounded),
                      title: Text(s.autoTranslateTitle),
                      subtitle: Text(s.autoTranslateSubtitle),
                      value: settings.autoTranslateImports,
                      onChanged: (v) => provider.updateSettings(
                        settings.copyWith(autoTranslateImports: v),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(s.manageCategoriesTags),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const CategoriesTagsScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.egg_alt_outlined),
                      title: Text(s.nutritionDb),
                      subtitle: Text(s.nutritionDbSubtitle),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NutritionDbScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: settings.hasEffectiveAiAccess
                                ? cs.primary
                                : cs.error,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.isEn
                                      ? 'Built-in AI trial credits'
                                      : 'Бесплатный ИИ ChefBook',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyLarge
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  settings.hasAiKey
                                      ? (s.isEn
                                          ? 'Personal API key active — credits are not spent'
                                          : 'Активен ваш API-ключ — счётчик не тратится')
                                      : (s.isEn
                                          ? '${settings.freeAiCreditsRemaining} of ${AppSettings.defaultFreeAiCredits} remaining'
                                          : 'Осталось ${settings.freeAiCreditsRemaining} из ${AppSettings.defaultFreeAiCredits} AI-запросов'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            key: const Key('reset_ai_credits_btn'),
                            onPressed: () async {
                              await provider.resetFreeAiCredits();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    s.isEn
                                        ? 'Trial AI counter reset to ${AppSettings.defaultFreeAiCredits}.'
                                        : 'Счётчик сброшен: ${AppSettings.defaultFreeAiCredits} из ${AppSettings.defaultFreeAiCredits}.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: Text(
                              s.isEn ? 'Reset' : 'Сбросить',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    // BYOK: спрятан внутри раскрывающейся плитки
                    ExpansionTile(
                      leading: const Icon(Icons.key_outlined),
                      title: Text(s.byokAiTitle),
                      subtitle: Text(
                        settings.hasAiKey
                            ? '${settings.aiProvider.label} · ${settings.aiModel}'
                            : s.byokAiSubtitle,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        Text(
                          s.aiDescription,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<AiProvider>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: AiProvider.gemini,
                                label: Text('Google Gemini'),
                              ),
                              ButtonSegment(
                                value: AiProvider.openai,
                                label: Text('OpenAI'),
                              ),
                            ],
                            selected: {settings.aiProvider},
                            onSelectionChanged: (set) {
                              final next = set.first;
                              _modelCtrl.text = next.defaultModel;
                              provider.updateSettings(
                                settings.copyWith(
                                  aiProvider: next,
                                  aiModel: next.defaultModel,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _apiKeyCtrl,
                          obscureText: _obscureKey,
                          decoration: InputDecoration(
                            labelText: '${settings.aiProvider.label} API Key',
                            hintText: settings.aiProvider == AiProvider.gemini
                                ? 'AQ.... / AIza...'
                                : 'sk-...',
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureKey
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _modelCtrl,
                          decoration: InputDecoration(
                            labelText: s.aiModelLabel,
                            hintText: 'gemini-3.5-flash-lite / gpt-4o-mini',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: () async {
                                  await provider.updateSettings(
                                    settings.copyWith(
                                      aiApiKey: _apiKeyCtrl.text.trim(),
                                      aiModel: _modelCtrl.text.trim().isEmpty
                                          ? settings.aiProvider.defaultModel
                                          : _modelCtrl.text.trim(),
                                    ),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(s.aiSavedMsg)),
                                  );
                                },
                                child: Text(s.saveKey),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: _testingAi
                                  ? null
                                  : () async {
                                      setState(() => _testingAi = true);
                                      final tempSettings = settings.copyWith(
                                        aiApiKey: _apiKeyCtrl.text.trim(),
                                        aiModel: _modelCtrl.text.trim().isEmpty
                                            ? settings.aiProvider.defaultModel
                                            : _modelCtrl.text.trim(),
                                      );
                                      final msg = await provider.aiService
                                          .testConnection(tempSettings);
                                      if (!context.mounted) return;
                                      setState(() => _testingAi = false);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(msg)),
                                      );
                                    },
                              child: Text(_testingAi ? s.testingBtn : s.testBtn),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    ExpansionTile(
                      leading: Icon(
                        Icons.travel_explore_rounded,
                        color: settings.hasSearchProxy
                            ? cs.secondary
                            : cs.onSurfaceVariant,
                      ),
                      title: Text(s.searchProxyTitle),
                      subtitle: Text(
                        settings.hasSearchProxy
                            ? settings.searchProxyUrl!
                            : s.searchProxySubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      children: [
                        TextField(
                          controller: _searchProxyCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: s.searchProxyUrlLabel,
                            hintText:
                                'https://chefbook-search-proxy.yourname.workers.dev',
                            prefixIcon: const Icon(Icons.public_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: () async {
                                  final raw = _searchProxyCtrl.text.trim();
                                  await provider.updateSettings(
                                    settings.copyWith(
                                      searchProxyUrl: raw.isEmpty ? null : raw,
                                      clearSearchProxyUrl: raw.isEmpty,
                                    ),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(s.searchProxySavedMsg),
                                    ),
                                  );
                                },
                                child: Text(s.save),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: _testingProxy
                                  ? null
                                  : () async {
                                      setState(() => _testingProxy = true);
                                      final res = await provider.searchService
                                          .testSearchProxy(
                                        _searchProxyCtrl.text.trim(),
                                      );
                                      if (!context.mounted) return;
                                      setState(() => _testingProxy = false);
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(res.message)),
                                      );
                                    },
                              child: Text(
                                _testingProxy ? s.testingBtn : s.testBtn,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.restore_rounded, color: cs.error),
                      title: Text(
                        s.resetDemoTitle,
                        style: TextStyle(color: cs.error),
                      ),
                      subtitle: Text(s.resetDemoSubtitle),
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(s.resetDemoDialogTitle),
                            content: Text(s.resetDemoDialogBody),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: Text(s.cancel),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: cs.error,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: Text(s.reset),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await provider.resetToDemoData();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.demoRestoredMsg)),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ==================== СЛОЙ 3: О ПРИЛОЖЕНИИ ====================
              _SectionHeader(s.settingsAboutHeader),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.update_rounded),
                      title: Text(s.autoCheckUpdatesTitle),
                      subtitle: Text(s.autoCheckUpdatesSubtitle),
                      value: settings.autoCheckUpdates,
                      onChanged: (v) => provider.updateSettings(
                        settings.copyWith(autoCheckUpdates: v),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded),
                      title: Text(s.appVersionLabel),
                      subtitle: Text(
                        'ChefBook v${UpdateService.currentVersion} (build ${UpdateService.currentBuildNumber})',
                      ),
                      trailing: settings.developerModeEnabled
                          ? Chip(
                              visualDensity: VisualDensity.compact,
                              label: const Text('DEV'),
                              backgroundColor: cs.primaryContainer,
                            )
                          : null,
                      onTap: () => _onVersionTap(provider, s),
                    ),
                  ],
                ),
              ),

              // ==================== СКРЫТЫЙ РАЗДЕЛ: ДЛЯ РАЗРАБОТЧИКОВ ====================
              if (settings.developerModeEnabled) ...[
                const SizedBox(height: 20),
                _SectionHeader(s.settingsDeveloperHeader),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _CopyableCredentialRow(
                          label: 'Android Package ID',
                          value: GoogleDriveSyncService.androidPackageId,
                          copiedLabel: s.copied,
                        ),
                        const SizedBox(height: 8),
                        _CopyableCredentialRow(
                          label: 'Release Keystore SHA-1',
                          value: GoogleDriveSyncService.androidReleaseSha1,
                          copiedLabel: s.copied,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _folderCtrl,
                          decoration: InputDecoration(
                            labelText: s.driveFolderNameLabel,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.appDataFolderTitle),
                          subtitle: Text(s.appDataFolderSubtitle),
                          value: settings.googleDriveUseAppData,
                          onChanged: (v) => provider.updateSettings(
                            settings.copyWith(googleDriveUseAppData: v),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _clientIdCtrl,
                          decoration: InputDecoration(
                            labelText: s.webClientIdLabel,
                            hintText:
                                '1234567890-xxxx.apps.googleusercontent.com',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _manifestUrlCtrl,
                          decoration: InputDecoration(
                            labelText: s.customManifestUrlLabel,
                            hintText: UpdateService.defaultManifestUrl,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonal(
                            onPressed: () async {
                              final manifest = _manifestUrlCtrl.text.trim();
                              final clientId = _clientIdCtrl.text.trim();
                              await provider.updateSettings(
                                settings.copyWith(
                                  googleDriveFolderName:
                                      _folderCtrl.text.trim().isEmpty
                                          ? 'ChefBook'
                                          : _folderCtrl.text.trim(),
                                  googleClientIdWeb:
                                      clientId.isEmpty ? null : clientId,
                                  clearGoogleClientIdWeb: clientId.isEmpty,
                                  customUpdateManifestUrl:
                                      manifest.isEmpty ? null : manifest,
                                  clearCustomUpdateManifestUrl:
                                      manifest.isEmpty,
                                ),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.driveParamsSaved)),
                              );
                            },
                            child: Text(s.saveDriveParams),
                          ),
                        ),
                        const Divider(height: 24),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.data_object_rounded),
                          title: Text(s.jsonTextTransfer),
                          subtitle: Text(s.clipboardBackupSubtitle),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () =>
                              _openClipboardJsonSheet(context, provider, s),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openClipboardJsonSheet(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.jsonTextTransfer,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () async {
                    final jsonStr = provider.exportBackupJsonPretty();
                    await Clipboard.setData(ClipboardData(text: jsonStr));
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.jsonCopiedMsg)),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(s.copyCurrentDbJson),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                minLines: 4,
                maxLines: 7,
                decoration: InputDecoration(
                  labelText: s.pasteBackupJsonLabel,
                  hintText: '{"schemaVersion": 1, "recipes": [...]}',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () async {
                    final raw = ctrl.text.trim();
                    if (raw.isEmpty) return;
                    Navigator.pop(ctx);
                    await SyncScreen.askFriendlyMergeAndImport(
                      context,
                      provider,
                      raw,
                      s,
                    );
                  },
                  child: Text(s.importFromTextBtn),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showChefNameDialog(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    final ctrl = TextEditingController(text: provider.settings.chefName);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.chefNameTitle),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: s.chefNameHint,
            helperText: s.chefNameSubtitle,
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (saved == true) {
      await provider.setChefName(ctrl.text);
    }
    ctrl.dispose();
  }

  Widget _buildVoiceSettingsCard(
    BuildContext context,
    AppProvider provider,
    AppSettings settings,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final isPro = settings.voiceRecognitionMode.isAiPro;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.mic_rounded,
                  color: isPro ? cs.tertiary : cs.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.voiceSettingsTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isPro ? cs.tertiaryContainer : cs.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isPro ? s.voiceModeBadgePro : s.voiceModeBadgeFree,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isPro
                              ? cs.onTertiaryContainer
                              : cs.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<VoiceRecognitionMode>(
                key: const Key('voice_mode_selector'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: VoiceRecognitionMode.deviceFree,
                    icon: const Icon(Icons.mic_none_rounded, size: 17),
                    label: Text(s.voiceModeFreeLabel),
                  ),
                  ButtonSegment(
                    value: VoiceRecognitionMode.aiPro,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: Text(s.voiceModeAiProLabel),
                  ),
                ],
                selected: {settings.voiceRecognitionMode},
                onSelectionChanged: (set) {
                  provider.setVoiceRecognitionMode(set.first);
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isPro ? s.voiceModeAiProDesc : s.voiceModeFreeDesc,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (isPro) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AiProvider>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: AiProvider.gemini,
                      label: Text('Google Gemini'),
                    ),
                    ButtonSegment(
                      value: AiProvider.openai,
                      label: Text('OpenAI'),
                    ),
                  ],
                  selected: {settings.aiProvider},
                  onSelectionChanged: (set) {
                    final next = set.first;
                    _modelCtrl.text = next.defaultModel;
                    provider.updateSettings(
                      settings.copyWith(
                        aiProvider: next,
                        aiModel: next.defaultModel,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('voice_pro_api_key_field'),
                controller: _apiKeyCtrl,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: '${settings.aiProvider.label} API Key',
                  hintText: settings.aiProvider == AiProvider.gemini
                      ? 'AQ.... / AIza...'
                      : 'sk-...',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('voice_pro_model_field'),
                controller: _modelCtrl,
                decoration: InputDecoration(
                  labelText: s.aiModelLabel,
                  hintText: 'gemini-3.5-flash-lite / gpt-4o-mini',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton(
                    key: const Key('voice_pro_save_btn'),
                    onPressed: () async {
                      await provider.updateSettings(
                        settings.copyWith(
                          aiApiKey: _apiKeyCtrl.text.trim(),
                          aiModel: _modelCtrl.text.trim().isEmpty
                              ? settings.aiProvider.defaultModel
                              : _modelCtrl.text.trim(),
                        ),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.aiSavedMsg)),
                      );
                    },
                    child: Text(s.saveKey),
                  ),
                  OutlinedButton.icon(
                    key: const Key('voice_pro_test_btn'),
                    onPressed: _testingVoicePro
                        ? null
                        : () async {
                            setState(() {
                              _testingVoicePro = true;
                              _voiceProTestResult = null;
                            });
                            final tempSettings = settings.copyWith(
                              aiApiKey: _apiKeyCtrl.text.trim(),
                              aiModel: _modelCtrl.text.trim().isEmpty
                                  ? settings.aiProvider.defaultModel
                                  : _modelCtrl.text.trim(),
                            );
                            final res = await provider.aiService
                                .testVoiceProConnection(tempSettings);
                            if (!context.mounted) return;
                            setState(() {
                              _testingVoicePro = false;
                              _voiceProTestOk = res.ok;
                              _voiceProTestResult = res.message;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res.message)),
                            );
                          },
                    icon: _testingVoicePro
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.graphic_eq_rounded, size: 18),
                    label: Text(
                      _testingVoicePro
                          ? s.voiceAiProTestingBtn
                          : s.voiceAiProTestBtn,
                    ),
                  ),
                ],
              ),
              if (_voiceProTestResult != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _voiceProTestOk == true
                        ? cs.primaryContainer.withValues(alpha: 0.55)
                        : cs.errorContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  child: Text(
                    _voiceProTestResult!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _voiceProTestOk == true
                              ? cs.onPrimaryContainer
                              : cs.onErrorContainer,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                s.voiceFutureProNote,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 0.6,
            ),
      ),
    );
  }
}

class _CopyableCredentialRow extends StatelessWidget {
  final String label;
  final String value;
  final String copiedLabel;

  const _CopyableCredentialRow({
    required this.label,
    required this.value,
    required this.copiedLabel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: cs.primary,
                      ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: cs.onSurface,
                      ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: copiedLabel,
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(seconds: 2),
                  content: Text('$copiedLabel: $label'),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
