import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/backup_payload.dart';
import '../models/recipe_card_payload.dart';
import '../models/recipe_book.dart';
import '../providers/app_provider.dart';
import '../services/update_service.dart';
import '../theme/chef_theme.dart';
import '../utils/file_export_helper.dart';
import '../utils/formatters.dart';
import '../widgets/update_dialog.dart';
import 'recipe_preview_screen.dart';

/// Чистый экран «Облако и бэкап / Cloud & Backup» (Zero-Jargon UX):
/// 1. Hero-карточка активного хранилища и статуса
/// 2. Выбор хранилища: На этом устройстве / Google Диск / Apple iCloud
/// 3. Перенос файла базы (.chefbook / .json)
/// 4. Обновления приложения
class SyncScreen extends StatelessWidget {
  final VoidCallback? onOpenDrawer;

  const SyncScreen({super.key, this.onOpenDrawer});

  bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final settings = provider.settings;
    final s = AppStrings.forCode(settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final isGoogleConnected = settings.connectedGoogleEmail != null;
    final hasUpdate = provider.availableUpdate != null;

    final estimatedBytes = utf8.encode(
      jsonEncode(provider.buildBackupPayload().toJson()),
    ).length;
    final sizeLabel = estimatedBytes >= 1024 * 1024
        ? '${(estimatedBytes / (1024 * 1024)).toStringAsFixed(1)} ${s.isEn ? 'MB' : 'МБ'}'
        : '${(estimatedBytes / 1024).ceil()} ${s.isEn ? 'KB' : 'КБ'}';

    final String activeTitle;
    final IconData activeIcon;
    final Color activeBg;
    final Color activeFg;
    switch (settings.storagePreference) {
      case AppSettings.storageGoogleDrive:
        activeTitle = s.storageGoogleDriveTitle;
        activeIcon = isGoogleConnected
            ? Icons.cloud_done_rounded
            : Icons.cloud_queue_rounded;
        activeBg = isGoogleConnected
            ? cs.secondaryContainer
            : cs.primaryContainer;
        activeFg = isGoogleConnected
            ? cs.onSecondaryContainer
            : cs.onPrimaryContainer;
      case AppSettings.storageICloud:
        activeTitle = s.storageICloudTitle;
        activeIcon = Icons.cloud_done_rounded;
        activeBg = cs.secondaryContainer;
        activeFg = cs.onSecondaryContainer;
      default:
        activeTitle = s.storageLocalTitle;
        activeIcon = Icons.smartphone_rounded;
        activeBg = cs.surfaceContainerHigh;
        activeFg = cs.primary;
    }

    return Scaffold(
      appBar: AppBar(
        leading: onOpenDrawer != null
            ? IconButton(
                tooltip: s.menuTooltip,
                icon: const Icon(Icons.menu_rounded),
                onPressed: onOpenDrawer,
              )
            : null,
        title: Text(s.cloudAndBackupTitle),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 60),
            children: [
              // 1. Hero-карточка статуса хранилища
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: activeBg,
                              borderRadius:
                                  BorderRadius.circular(ChefTokens.radiusSm),
                            ),
                            child: Icon(activeIcon, color: activeFg, size: 26),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeTitle,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${ChefFormatters.recipesCount(provider.recipes.length, localeCode: s.localeCode)} · '
                                  '${provider.notes.length} ${s.isEn ? 'notes' : 'заметок'} · ~$sizeLabel',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (settings.connectedGoogleEmail != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    settings.connectedGoogleEmail!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.secondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ] else if (settings.lastSyncAt != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    ChefFormatters.formatRelativeTime(
                                      settings.lastSyncAt,
                                      localeCode: s.localeCode,
                                    ),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: settings.storagePreference ==
                                AppSettings.storageGoogleDrive
                            ? FilledButton.icon(
                                onPressed: provider.isSyncing
                                    ? null
                                    : () async {
                                        final msg = isGoogleConnected
                                            ? (await provider
                                                    .syncWithGoogleDrive())
                                                .message
                                            : await _signInAndSync(provider);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(content: Text(msg)),
                                        );
                                      },
                                icon: provider.isSyncing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        isGoogleConnected
                                            ? Icons.sync_rounded
                                            : Icons.login_rounded,
                                        size: 18,
                                      ),
                                label: Text(
                                  provider.isSyncing
                                      ? s.syncing
                                      : (isGoogleConnected
                                          ? s.syncNow
                                          : s.signInGoogle),
                                ),
                              )
                            : FilledButton.tonalIcon(
                                onPressed: () =>
                                    _saveBackupToDriveOrFiles(context, provider, s),
                                icon: const Icon(
                                  Icons.backup_outlined,
                                  size: 18,
                                ),
                                label: Text(s.saveCopyToDriveFiles),
                              ),
                      ),
                      if (settings.storagePreference ==
                              AppSettings.storageGoogleDrive &&
                          isGoogleConnected) ...[
                        const SizedBox(height: 8),
                        const Divider(height: 1),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: settings.autoSyncOnChanges,
                          title: Text(
                            s.autoSyncOnChangesTitle,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          subtitle: Text(
                            s.autoSyncOnChangesSubtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onChanged: (val) => provider.updateSettings(
                            settings.copyWith(autoSyncOnChanges: val),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 2. Выбор активного хранилища (чистые радио-карточки)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  s.cloudActiveStorageHeader,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.primary,
                        letterSpacing: 0.6,
                      ),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    _StorageOptionTile(
                      icon: Icons.smartphone_rounded,
                      title: s.storageLocalTitle,
                      subtitle: s.storageLocalDesc,
                      selected: settings.storagePreference ==
                          AppSettings.storageLocal,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        provider.setStoragePreference(AppSettings.storageLocal);
                      },
                    ),
                    const Divider(height: 1),
                    _StorageOptionTile(
                      icon: Icons.cloud_done_outlined,
                      title: s.storageGoogleDriveTitle,
                      subtitle: isGoogleConnected
                          ? settings.connectedGoogleEmail!
                          : s.storageGoogleDriveDesc,
                      selected: settings.storagePreference ==
                          AppSettings.storageGoogleDrive,
                      trailingAction: isGoogleConnected
                          ? TextButton(
                              onPressed: provider.signOutGoogle,
                              child: Text(s.disconnect),
                            )
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        provider.setStoragePreference(
                          AppSettings.storageGoogleDrive,
                        );
                      },
                    ),
                    const Divider(height: 1),
                    _StorageOptionTile(
                      icon: Icons.cloud_outlined,
                      title: s.storageICloudTitle,
                      subtitle: _isIos
                          ? s.storageICloudDescIos
                          : s.storageICloudDescOther,
                      selected: settings.storagePreference ==
                          AppSettings.storageICloud,
                      enabled: _isIos,
                      onTap: _isIos
                          ? () {
                              HapticFeedback.selectionClick();
                              provider.setStoragePreference(
                                AppSettings.storageICloud,
                              );
                            }
                          : null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 3. Перенос файла базы (.chefbook)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  s.cloudFileTransferHeader,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.primary,
                        letterSpacing: 0.6,
                      ),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cs.primaryContainer,
                        child: Icon(
                          Icons.cloud_upload_outlined,
                          color: cs.onPrimaryContainer,
                          size: 20,
                        ),
                      ),
                      title: Text(s.saveCopyToDriveFiles),
                      subtitle: Text(s.saveCopyToDriveFilesSub),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          _saveBackupToDriveOrFiles(context, provider, s),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cs.secondaryContainer,
                        child: Icon(
                          Icons.cloud_download_outlined,
                          color: cs.onSecondaryContainer,
                          size: 20,
                        ),
                      ),
                      title: Text(s.loadAndMergeFromFile),
                      subtitle: Text(s.loadAndMergeFromFileSub),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _importBackupFile(context, provider, s),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.share_outlined),
                      title: Text(s.shareBookFile),
                      subtitle: Text(s.shareBookFileSub),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _shareBackupFile(context, provider, s),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 4. Обновления приложения
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  s.updatesHeader,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.primary,
                        letterSpacing: 0.6,
                      ),
                ),
              ),
              Card(
                child: ListTile(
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
                  ),
                  trailing: provider.isCheckingUpdate
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : FilledButton.tonal(
                          onPressed: () =>
                              _handleUpdateCheck(context, provider, s),
                          child: Text(hasUpdate ? s.open : s.testBtn),
                        ),
                  onTap: () => _handleUpdateCheck(context, provider, s),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _signInAndSync(AppProvider provider) async {
    final signInRes = await provider.signInGoogle();
    if (!signInRes.success) return signInRes.message;
    final syncRes = await provider.syncWithGoogleDrive();
    return syncRes.message;
  }

  Future<void> _handleUpdateCheck(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    if (provider.availableUpdate != null) {
      await UpdateDialog.show(context, provider.availableUpdate!);
      return;
    }
    final update = await provider.checkForUpdates();
    if (!context.mounted) return;
    if (update != null) {
      await UpdateDialog.show(context, update);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.updateStatusMessage ?? s.upToDateMessage),
        ),
      );
    }
  }

  Future<void> _saveBackupToDriveOrFiles(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    try {
      await provider.flushPendingSaves();
      final jsonStr = provider.exportBackupJsonPretty();
      final saved = await saveBackupToDeviceOrShare(
        filename: 'chefbook_backup.chefbook',
        jsonContent: jsonStr,
        dialogTitle: s.saveCopyToDriveFiles,
        shareText: s.saveCopyToDriveFiles,
      );
      if (!context.mounted) return;
      if (saved) {
        await provider.updateSettings(
          provider.settings.copyWith(
            lastSyncAt: DateTime.now().toUtc(),
            lastSyncStatus: s.isEn
                ? 'Backup saved (${provider.recipes.length} recipes)'
                : 'Копия сохранена (${provider.recipes.length} рец.)',
          ),
        );
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved ? s.backupSavedMsg : s.backupCancelledMsg),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${s.isEn ? 'Export error' : 'Ошибка экспорта'}: $e'),
        ),
      );
    }
  }

  Future<void> _shareBackupFile(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    try {
      await provider.flushPendingSaves();
      final jsonStr = provider.exportBackupJsonPretty();
      final dateStamp = DateTime.now().toIso8601String().split('T').first;
      await exportJsonFile(
        filename: 'chefbook_$dateStamp.chefbook',
        jsonContent: jsonStr,
        shareText: s.shareBookFile,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.backupSavedMsg)),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${s.isEn ? 'Export error' : 'Ошибка экспорта'}: $e'),
        ),
      );
    }
  }

  Future<void> _importBackupFile(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: s.loadAndMergeFromFile,
        type: FileType.any,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final rawJson = utf8.decode(bytes, allowMalformed: true);
      if (!context.mounted) return;
      await askFriendlyMergeAndImport(context, provider, rawJson, s);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${s.isEn ? 'File error' : 'Ошибка файла'}: $e'),
        ),
      );
    }
  }

  static Future<void> askFriendlyMergeAndImport(
    BuildContext context,
    AppProvider provider,
    String rawJson,
    AppStrings s,
  ) async {
    final chefCard = RecipeCardPayload.tryParse(rawJson);
    if (chefCard != null) {
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipePreviewScreen.fromChefCard(card: chefCard),
        ),
      );
      return;
    }

    int fileRecipeCount = 0;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        fileRecipeCount = ChefBookBackupPayload.fromJson(decoded).recipes.length;
      }
    } catch (_) {}

    if (!context.mounted) return;
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.restoreModeTitle),
        content: Text(
          s.friendlyMergeBody(fileRecipeCount, provider.recipes.length),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'replace'),
            child: Text(s.replaceCurrentDbBtn),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'merge'),
            child: Text(s.mergeAllRecipesBtn),
          ),
        ],
      ),
    );
    if (mode == null) return;

    String? targetBookId;
    if (mode == 'merge' && context.mounted) {
      final pick = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(s.importIntoBookTitle),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, '__keep__'),
              child: Text(s.importKeepBookOption),
            ),
            for (final b in provider.books)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, b.id),
                child: Text(provider.bookDisplayName(b)),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, '__new__'),
              child: Text(s.importCreateNewBookOption),
            ),
          ],
        ),
      );
      if (pick == null) return;
      if (pick == '__new__') {
        if (!context.mounted) return;
        final ctrl = TextEditingController();
        final name = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(s.createBookTitle),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(labelText: s.bookNameLabel),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(s.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: Text(s.save),
              ),
            ],
          ),
        );
        if (name == null || name.isEmpty) return;
        final now = DateTime.now().toUtc();
        final book = await provider.saveBook(
          RecipeBook(
            id: 'book_${now.microsecondsSinceEpoch}',
            name: name,
            iconName: 'storefront',
            hiddenFromOverview: true,
            sortOrder: provider.books.length,
            createdAt: now,
            updatedAt: now,
          ),
        );
        targetBookId = book.id;
      } else if (pick != '__keep__') {
        targetBookId = pick;
      }
    }

    final res = await provider.importBackupJson(
      rawJson,
      merge: mode == 'merge',
      targetBookId: targetBookId,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }
}

class _StorageOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final Widget? trailingAction;
  final VoidCallback? onTap;

  const _StorageOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.enabled = true,
    this.trailingAction,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: ListTile(
        leading: Icon(
          icon,
          color: selected ? cs.primary : cs.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?trailingAction,
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? cs.primary : cs.outline,
            ),
          ],
        ),
        onTap: enabled ? onTap : null,
      ),
    );
  }
}
