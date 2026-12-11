import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../models/app_update_info.dart';
import '../services/update_service.dart';
import '../theme/chef_theme.dart';
import 'chef_brand_logo.dart';

/// Диалог доступного обновления ChefBook с логотипом, описанием изменений и ссылками на установку
class UpdateDialog extends StatelessWidget {
  final AppUpdateInfo update;

  const UpdateDialog({
    super.key,
    required this.update,
  });

  static Future<void> show(BuildContext context, AppUpdateInfo update) {
    return showDialog<void>(
      context: context,
      builder: (_) => UpdateDialog(update: update),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final notes = update.releaseNotesFor(s.localeCode);
    final sizeText = update.formattedApkSize;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      title: Row(
        children: [
          const ChefBrandLogo(size: 46, borderRadius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.updateDialogTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'v${UpdateService.currentVersion} → v${update.version}'
                  '${update.buildNumber > 0 ? ' (build ${update.buildNumber})' : ''}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.primary,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sizeText != null || update.apkFileName != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.android_rounded, size: 16, color: cs.secondary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        [
                          if (update.apkFileName != null &&
                              update.apkFileName!.isNotEmpty)
                            update.apkFileName!,
                          ?sizeText,
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (notes.isNotEmpty) ...[
              Text(
                s.whatsNew,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                ),
                child: Text(
                  notes,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (isIos)
              Text(
                s.iosUpdateHint,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else if (kIsWeb)
              Text(
                s.webUpdateHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final target = isIos ? update.driveFolderUrl : update.downloadUrl;
                  launchUrl(
                    Uri.parse(target),
                    mode: LaunchMode.externalApplication,
                  );
                },
                icon: Icon(
                  isIos ? Icons.folder_open_rounded : Icons.download_rounded,
                  size: 18,
                ),
                label: Text(isIos ? s.openDriveFolder : s.downloadAndInstall),
              ),
            ),
            if (!isIos) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    launchUrl(
                      Uri.parse(update.driveFolderUrl),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  icon: const Icon(Icons.folder_shared_outlined, size: 18),
                  label: Text(s.openDriveFolder),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.later),
        ),
      ],
    );
  }
}
