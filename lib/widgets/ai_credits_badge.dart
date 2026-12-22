import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../theme/chef_theme.dart';

/// Индикатор оставшихся бесплатных AI-запросов (или активного BYOK-ключа).
class AiCreditsBadge extends StatelessWidget {
  final AppSettings settings;
  final bool compact;
  final VoidCallback? onOpenSettings;

  const AiCreditsBadge({
    super.key,
    required this.settings,
    this.compact = false,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = AppStrings.forCode(settings.localeCode);

    if (settings.hasAiKey) {
      if (compact) return const SizedBox.shrink();
      return Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(Icons.key_rounded, size: 15, color: cs.primary),
        label: Text(
          '${settings.aiProvider.label} · ${settings.aiModel}',
          style: const TextStyle(fontSize: 12),
        ),
      );
    }

    if (!settings.isUsingTrialAiCredits) {
      if (compact) return const SizedBox.shrink();
      return Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(Icons.auto_awesome_rounded, size: 15, color: cs.primary),
        label: const Text('ChefBook Pro AI', style: TextStyle(fontSize: 12)),
      );
    }

    final remaining = settings.freeAiCreditsRemaining;
    final total = AppSettings.defaultFreeAiCredits;

    if (remaining > 0) {
      final text = s.isEn
          ? 'Free AI: $remaining of $total left'
          : 'Бесплатный ИИ: осталось $remaining из $total';
      if (compact) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: cs.secondaryContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome_rounded, size: 13, color: cs.primary),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: cs.onSecondaryContainer,
                      ),
                ),
              ),
            ],
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: cs.secondaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
        ),
        child: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 18, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: cs.onSecondaryContainer,
                    ),
              ),
            ),
            if (onOpenSettings != null)
              TextButton(
                onPressed: onOpenSettings,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(s.settings),
              ),
          ],
        ),
      );
    }

    final exhaustedText = s.isEn
        ? 'Free AI trial credits used up (0/$total). Reset counter in Settings or add your own API key.'
        : 'Бесплатные AI-запросы закончились (0/$total). Сбросьте счётчик в Настройках или добавьте свой ключ.';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: cs.errorContainer.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: compact ? 16 : 18,
            color: cs.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              exhaustedText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onErrorContainer,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          if (onOpenSettings != null)
            TextButton(
              onPressed: onOpenSettings,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: cs.onErrorContainer,
              ),
              child: Text(s.settings),
            ),
        ],
      ),
    );
  }
}
