import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/kitchen_timer.dart';
import '../providers/timer_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';

/// Закреплённая полоса активных кухонных таймеров над NavigationBar (слушает ТОЛЬКО TimerProvider)
class ActiveTimerBar extends StatelessWidget {
  const ActiveTimerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final timerProvider = context.watch<TimerProvider>();
    final timers = timerProvider.timers;
    if (timers.isEmpty) return const SizedBox.shrink();

    final s = AppStrings.of(context);
    final primary = _pickPrimaryTimer(timers);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final accentColor = primary.isFinished
        ? sem.timerDone
        : (primary.isRunning ? sem.timerRunning : sem.timerPaused);

    return Material(
      color: primary.isFinished ? cs.secondaryContainer : cs.surfaceContainerHigh,
      elevation: 4,
      child: InkWell(
        onTap: () => showAllTimersSheet(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: ChefTokens.timerBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      primary.isFinished
                          ? s.timerDoneBanner
                          : ChefFormatters.formatTimerSeconds(
                              primary.remainingSeconds,
                            ),
                      style: ChefTextStyles.timerClock(
                        context,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            primary.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          if (primary.recipeTitle != null)
                            Text(
                              primary.recipeTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    if (timers.length > 1)
                      Container(
                        margin: const EdgeInsets.only(right: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusPill),
                        ),
                        child: Text(
                          '+${timers.length - 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () =>
                          timerProvider.addTimerSeconds(primary.id, 60),
                      child: Text(s.addOneMinShort),
                    ),
                    IconButton(
                      tooltip: primary.isRunning ? s.pause : s.start,
                      icon: Icon(
                        primary.isFinished
                            ? Icons.check_circle_rounded
                            : (primary.isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                        color: accentColor,
                      ),
                      onPressed: () {
                        if (primary.isFinished) {
                          timerProvider.removeTimer(primary.id);
                        } else {
                          timerProvider.toggleTimerPause(primary.id);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: s.deleteTimerTooltip,
                      icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant),
                      onPressed: () => timerProvider.removeTimer(primary.id),
                    ),
                  ],
                ),
              ),
            ),
            LinearProgressIndicator(
              value: primary.progress,
              minHeight: 3,
              backgroundColor: cs.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ],
        ),
      ),
    );
  }

  KitchenTimer _pickPrimaryTimer(List<KitchenTimer> timers) {
    final finished = timers.where((t) => t.isFinished).toList();
    if (finished.isNotEmpty) return finished.first;
    final running = timers.where((t) => t.isRunning).toList()
      ..sort((a, b) => a.remainingSeconds.compareTo(b.remainingSeconds));
    if (running.isNotEmpty) return running.first;
    return timers.first;
  }

  /// Модальный лист управления всеми активными таймерами + быстрые пресеты
  static Future<void> showAllTimersSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AllTimersSheet(),
    );
  }
}

class _AllTimersSheet extends StatelessWidget {
  const _AllTimersSheet();

  @override
  Widget build(BuildContext context) {
    final timerProvider = context.watch<TimerProvider>();
    final timers = timerProvider.timers;
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);

    final presets = [
      (label: s.isEn ? '3 min' : '3 мин', sec: 180),
      (label: s.isEn ? '5 min' : '5 мин', sec: 300),
      (label: s.isEn ? '10 min' : '10 мин', sec: 600),
      (label: s.isEn ? '15 min' : '15 мин', sec: 900),
      (label: s.isEn ? '30 min' : '30 мин', sec: 1800),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  s.kitchenTimersCount(timers.length),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      _showNewTimerDialog(context, timerProvider, s),
                  icon: const Icon(Icons.add_alarm_rounded, size: 18),
                  label: Text(s.newItem),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final preset in presets)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.timer_outlined, size: 16),
                        label: Text(preset.label),
                        onPressed: () {
                          timerProvider.startTimer(
                            label: s.isEn
                                ? 'Timer ${preset.label}'
                                : 'Таймер ${preset.label}',
                            durationSeconds: preset.sec,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (timers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    s.noActiveTimers,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: timers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final t = timers[idx];
                    final accent = t.isFinished
                        ? sem.timerDone
                        : (t.isRunning ? sem.timerRunning : sem.timerPaused);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                      if (t.recipeTitle != null)
                                        Text(
                                          t.recipeTitle!,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  t.isFinished
                                      ? s.timerDoneBanner
                                      : ChefFormatters.formatTimerSeconds(
                                          t.remainingSeconds,
                                        ),
                                  style: ChefTextStyles.timerClock(
                                    context,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: t.progress,
                                minHeight: 4,
                                valueColor: AlwaysStoppedAnimation(accent),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      timerProvider.addTimerSeconds(t.id, 60),
                                  child: Text(s.addOneMin),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      timerProvider.resetTimer(t.id),
                                  child: Text(s.reset),
                                ),
                                FilledButton.tonal(
                                  onPressed: () =>
                                      timerProvider.toggleTimerPause(t.id),
                                  child: Text(t.isRunning ? s.pause : s.start),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  onPressed: () =>
                                      timerProvider.removeTimer(t.id),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showNewTimerDialog(
    BuildContext context,
    TimerProvider timerProvider,
    AppStrings s,
  ) async {
    final labelCtrl = TextEditingController(text: s.defaultTimerName);
    final minCtrl = TextEditingController(text: '10');
    final secCtrl = TextEditingController(text: '0');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.newTimerTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: InputDecoration(labelText: s.processNameLabel),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: s.minutesLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: secCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: s.secondsLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.launch),
          ),
        ],
      ),
    );

    if (created == true) {
      final m = int.tryParse(minCtrl.text.trim()) ?? 0;
      final sVal = int.tryParse(secCtrl.text.trim()) ?? 0;
      final total = m * 60 + sVal;
      if (total > 0) {
        timerProvider.startTimer(
          label: labelCtrl.text.trim().isEmpty
              ? s.defaultTimerName
              : labelCtrl.text.trim(),
          durationSeconds: total,
        );
      }
    }
    labelCtrl.dispose();
    minCtrl.dispose();
    secCtrl.dispose();
  }
}
