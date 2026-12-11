import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../widgets/chef_brand_logo.dart';

/// 20-секундный Zero-Config онбординг ChefBook (3 лёгких шага с кнопкой «Пропустить»)
class OnboardingScreen extends StatefulWidget {
  final bool isReplay;

  const OnboardingScreen({super.key, this.isReplay = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  late String _storagePref;
  late String _cookingMode;

  bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    final settings = context.read<AppProvider>().settings;
    _storagePref = settings.storagePreference;
    _cookingMode = settings.cookingMode;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skipped = false}) async {
    HapticFeedback.lightImpact();
    final provider = context.read<AppProvider>();
    await provider.completeOnboarding(
      storagePreference: skipped ? provider.settings.storagePreference : _storagePref,
      cookingMode: skipped ? provider.settings.cookingMode : _cookingMode,
    );
    if (!mounted) return;
    if (widget.isReplay && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _nextPage() {
    HapticFeedback.selectionClick();
    if (_pageIndex < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  void _prevPage() {
    if (_pageIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final settings = provider.settings;
    final s = AppStrings.forCode(settings.localeCode);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // Верхняя полоса навигации: Назад + Пропустить
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
                  child: Row(
                    children: [
                      if (_pageIndex > 0)
                        IconButton(
                          tooltip: s.backTooltip,
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: _prevPage,
                        )
                      else if (widget.isReplay)
                        IconButton(
                          tooltip: s.close,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(context).pop(),
                        )
                      else
                        const SizedBox(width: 48),
                      const Spacer(),
                      TextButton(
                        onPressed: () => _finish(skipped: true),
                        child: Text(s.skip),
                      ),
                    ],
                  ),
                ),

                // 3 экрана онбординга
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (idx) => setState(() => _pageIndex = idx),
                    children: [
                      _buildStep1Welcome(context, provider, settings, s, cs),
                      _buildStep2Storage(context, s, cs),
                      _buildStep3Style(context, s, cs),
                    ],
                  ),
                ),

                // Точки прогресса и главная кнопка
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < 3; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: _pageIndex == i ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _pageIndex == i
                                    ? cs.primary
                                    : cs.outlineVariant,
                                borderRadius: BorderRadius.circular(
                                  ChefTokens.radiusPill,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: _nextPage,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_pageIndex == 2 ? s.getStarted : s.next),
                              const SizedBox(width: 6),
                              Icon(
                                _pageIndex == 2
                                    ? Icons.check_rounded
                                    : Icons.arrow_forward_rounded,
                                size: 19,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Welcome(
    BuildContext context,
    AppProvider provider,
    AppSettings settings,
    AppStrings s,
    ColorScheme cs,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          const SizedBox(height: 8),
          const ChefBrandLogo(size: 80, borderRadius: 22),
          const SizedBox(height: 18),
          Text(
            s.onboardingWelcomeTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            s.onboardingWelcomeSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 24),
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
                          label: Text('Русский'),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text('English'),
                        ),
                      ],
                      selected: {settings.localeCode},
                      onSelectionChanged: (set) {
                        HapticFeedback.selectionClick();
                        provider.setLocaleCode(set.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    s.onboardingAppearance,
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
                          icon: const Icon(Icons.brightness_auto_rounded, size: 16),
                          label: Text(s.themeModeLabel(AppThemeMode.system)),
                        ),
                        ButtonSegment(
                          value: AppThemeMode.dark,
                          icon: const Icon(Icons.dark_mode_rounded, size: 16),
                          label: Text(s.themeModeLabel(AppThemeMode.dark)),
                        ),
                        ButtonSegment(
                          value: AppThemeMode.light,
                          icon: const Icon(Icons.light_mode_rounded, size: 16),
                          label: Text(s.themeModeLabel(AppThemeMode.light)),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (set) {
                        HapticFeedback.selectionClick();
                        provider.updateSettings(
                          settings.copyWith(themeMode: set.first),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Storage(
    BuildContext context,
    AppStrings s,
    ColorScheme cs,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.onboardingStorageTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            s.onboardingStorageSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 18),
          _SelectableChoiceCard(
            icon: Icons.smartphone_rounded,
            title: s.storageLocalTitle,
            subtitle: s.storageLocalDesc,
            selected: _storagePref == AppSettings.storageLocal,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _storagePref = AppSettings.storageLocal);
            },
          ),
          const SizedBox(height: 10),
          _SelectableChoiceCard(
            icon: Icons.cloud_done_outlined,
            title: s.storageGoogleDriveTitle,
            subtitle: s.storageGoogleDriveDesc,
            selected: _storagePref == AppSettings.storageGoogleDrive,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _storagePref = AppSettings.storageGoogleDrive);
            },
          ),
          const SizedBox(height: 10),
          _SelectableChoiceCard(
            icon: Icons.cloud_outlined,
            title: s.storageICloudTitle,
            subtitle: _isIos ? s.storageICloudDescIos : s.storageICloudDescOther,
            selected: _storagePref == AppSettings.storageICloud,
            enabled: _isIos,
            onTap: _isIos
                ? () {
                    HapticFeedback.selectionClick();
                    setState(() => _storagePref = AppSettings.storageICloud);
                  }
                : null,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainer,
              borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline_rounded, size: 18, color: cs.secondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.onboardingPrivacyNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3Style(
    BuildContext context,
    AppStrings s,
    ColorScheme cs,
  ) {
    final proChips = s.isEn
        ? const ['Tech Cards', 'Preps (Sub-recipes)', 'Brutto/Netto', 'Macros', 'Timers']
        : const ['Техкарты', 'Заготовки (П/Ф)', 'Брутто/Нетто', 'КБЖУ', 'Таймеры'];
    final homeChips = s.isEn
        ? const ['Clean Recipes', 'Servings', 'Shopping List', 'Calendar']
        : const ['Чистые рецепты', 'Порции', 'Покупки', 'Календарь'];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.onboardingStyleTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            s.onboardingStyleSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 18),
          _SelectableChoiceCard(
            icon: Icons.restaurant_menu_rounded,
            title: s.cookingModeProTitle,
            subtitle: s.cookingModeProDesc,
            chips: proChips,
            selected: _cookingMode == AppSettings.cookingModePro,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _cookingMode = AppSettings.cookingModePro);
            },
          ),
          const SizedBox(height: 12),
          _SelectableChoiceCard(
            icon: Icons.home_outlined,
            title: s.cookingModeHomeTitle,
            subtitle: s.cookingModeHomeDesc,
            chips: homeChips,
            selected: _cookingMode == AppSettings.cookingModeHome,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _cookingMode = AppSettings.cookingModeHome);
            },
          ),
        ],
      ),
    );
  }
}

class _SelectableChoiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> chips;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const _SelectableChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.chips = const [],
    required this.selected,
    this.enabled = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
          side: BorderSide(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: selected
                            ? cs.primaryContainer
                            : cs.surfaceContainerHigh,
                        borderRadius:
                            BorderRadius.circular(ChefTokens.radiusSm),
                      ),
                      child: Icon(
                        icon,
                        color: selected
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: selected ? cs.primary : cs.outline,
                    ),
                  ],
                ),
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in chips)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? cs.primaryContainer.withValues(alpha: 0.55)
                                : cs.surfaceContainer,
                            borderRadius:
                                BorderRadius.circular(ChefTokens.radiusPill),
                          ),
                          child: Text(
                            c,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
