import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import '../providers/timer_provider.dart';
import '../services/update_service.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import 'active_timer_bar.dart';
import 'chef_brand_logo.dart';
import 'update_dialog.dart';

/// Боковое меню ChefBook с новым логотипом, переключателем языка RU/EN, темы и проверкой обновлений
class ChefDrawer extends StatelessWidget {
  final VoidCallback onOpenSyncTab;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenAdvancedFilters;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenNutritionDb;
  final VoidCallback onOpenSettings;

  const ChefDrawer({
    super.key,
    required this.onOpenSyncTab,
    required this.onOpenHistory,
    required this.onOpenAdvancedFilters,
    required this.onOpenCategories,
    required this.onOpenNutritionDb,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = provider.settings;
    final hasUpdate = provider.availableUpdate != null;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Шапка бренда + мгновенный переключатель языка (RU/EN) и темы
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 10, 12),
              child: Row(
                children: [
                  const ChefBrandLogo(size: 48, borderRadius: 13),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ChefBook',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHigh,
                            borderRadius:
                                BorderRadius.circular(ChefTokens.radiusXs),
                          ),
                          child: Text(
                            s.brandSubtitle,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: s.switchLanguageTooltip,
                    child: InkWell(
                      onTap: provider.toggleLocaleQuick,
                      borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHigh,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusPill),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Text(
                          settings.localeCode.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    tooltip: isDark ? s.lightTheme : s.darkTheme,
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      color: cs.primary,
                    ),
                    onPressed: () => provider.toggleThemeQuick(),
                  ),
                ],
              ),
            ),

            // Компактный статус хранилища (На устройстве / Google Диск / Apple iCloud)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                color: cs.surfaceContainer,
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: settings.connectedGoogleEmail != null
                        ? cs.secondaryContainer
                        : cs.primaryContainer,
                    child: Icon(
                      settings.storagePreference == 'google_drive'
                          ? Icons.cloud_done_outlined
                          : (settings.storagePreference == 'icloud'
                              ? Icons.cloud_outlined
                              : Icons.smartphone_rounded),
                      size: 19,
                      color: settings.connectedGoogleEmail != null
                          ? cs.onSecondaryContainer
                          : cs.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    settings.storagePreference == 'google_drive'
                        ? (settings.connectedGoogleEmail ??
                            s.storageGoogleDriveTitle)
                        : (settings.storagePreference == 'icloud'
                            ? s.storageICloudTitle
                            : s.storageLocalTitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    settings.lastSyncAt != null
                        ? '${s.synchronization} · ${ChefFormatters.formatRelativeTime(settings.lastSyncAt, localeCode: s.localeCode)}'
                        : s.localDbBackup,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                  onTap: () {
                    Navigator.pop(context);
                    onOpenSyncTab();
                  },
                ),
              ),
            ),

            const SizedBox(height: 8),
            const Divider(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  ListTile(
                    leading: const Icon(Icons.history_rounded),
                    title: Text(s.viewHistory),
                    trailing: Text(
                      '${provider.recentlyViewedRecipes.length}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onOpenHistory();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.tune_rounded),
                    title: Text(s.advancedFilters),
                    trailing: provider.hasActiveAdvancedFilters
                        ? Icon(Icons.circle, size: 10, color: cs.primary)
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      onOpenAdvancedFilters();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(s.categoriesAndTags),
                    trailing: Text(
                      '${provider.categories.length} / ${provider.tags.length}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onOpenCategories();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.egg_alt_outlined),
                    title: Text(s.nutritionDb),
                    onTap: () {
                      Navigator.pop(context);
                      onOpenNutritionDb();
                    },
                  ),
                  Selector<TimerProvider, int>(
                    selector: (_, tp) => tp.timers.length,
                    builder: (context, timersCount, _) => ListTile(
                      leading: const Icon(Icons.timer_outlined),
                      title: Text(s.kitchenTimers),
                      trailing: timersCount > 0
                          ? Badge.count(count: timersCount)
                          : null,
                      onTap: () {
                        Navigator.pop(context);
                        ActiveTimerBar.showAllTimersSheet(context);
                      },
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Badge(
                      isLabelVisible: hasUpdate,
                      backgroundColor: cs.primary,
                      smallSize: 9,
                      child: const Icon(Icons.system_update_rounded),
                    ),
                    title: Text(s.checkForUpdates),
                    subtitle: Text(
                      hasUpdate
                          ? '${s.updateAvailableBadge} v${provider.availableUpdate!.version}'
                          : 'v${UpdateService.currentVersion} (build ${UpdateService.currentBuildNumber})',
                      style: TextStyle(
                        fontSize: 12,
                        color: hasUpdate ? cs.primary : cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: provider.isCheckingUpdate
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      final update = await provider.checkForUpdates();
                      if (!context.mounted) return;
                      navigator.pop();
                      if (update != null) {
                        await UpdateDialog.show(context, update);
                      } else {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              provider.updateStatusMessage ?? s.upToDateMessage,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: Text(s.settings),
                    subtitle: Text(s.settingsSubtitle),
                    onTap: () {
                      Navigator.pop(context);
                      onOpenSettings();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.bug_report_outlined),
                    title: Text(s.reportBugOrIdeaTitle),
                    subtitle: Text(s.reportBugOrIdeaSubtitle),
                    onTap: () async {
                      Navigator.pop(context);
                      final platform = kIsWeb
                          ? 'web'
                          : (defaultTargetPlatform == TargetPlatform.iOS
                              ? 'ios'
                              : 'android');
                      final uri = Uri.parse(
                        'https://ozzikun.github.io/chefbook/start/?v=v${UpdateService.currentVersion}&p=$platform#feedback',
                      );
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    },
                  ),
                ],
              ),
            ),

            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'ChefBook v${UpdateService.currentVersion} (${UpdateService.currentBuildNumber})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${ChefFormatters.recipesCount(provider.recipes.length, localeCode: s.localeCode)} · ${provider.prepRecipes.length} ${s.prepShort}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
