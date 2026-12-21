import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/kitchen_timer.dart';
import '../models/recipe_card_payload.dart';
import '../providers/app_provider.dart';
import '../providers/timer_provider.dart';
import '../services/share_intent_service.dart';
import '../theme/chef_theme.dart';
import '../utils/viral_share_codec.dart';
import '../widgets/active_timer_bar.dart';
import '../widgets/chef_brand_logo.dart';
import '../widgets/chef_drawer.dart';
import '../widgets/voice_dictation_sheet.dart';
import 'calendar_screen.dart';
import 'categories_tags_screen.dart';
import 'discover_screen.dart';
import 'history_screen.dart';
import 'import_search_screen.dart';
import 'notes_screen.dart';
import 'nutrition_db_screen.dart';
import 'recipe_editor_screen.dart';
import 'recipe_preview_screen.dart';
import 'recipes_screen.dart';
import 'settings_screen.dart';
import 'shopping_list_screen.dart';
import 'sync_screen.dart';

/// Корневая адаптивная оболочка ChefBook v1.4.0:
/// 5 вкладок с ленивой инициализацией (убирает микрофризы на старте),
/// Drawer, FAB «+ Добавить», ActiveTimerBar, Android Share Intent и открытие `.chefcard`/`.chefbook`.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _shareIntentService = ShareIntentService();

  int _selectedIndex = 0;
  StreamSubscription<KitchenTimer>? _timerDoneSub;
  StreamSubscription<String>? _shareIntentSub;
  StreamSubscription<String>? _shareFileSub;
  Timer? _startupBgTimer;

  // Ленивый массив вкладок: на первом кадре монтируется только вкладка 0 (Рецепты).
  // Остальные экраны создаются при первом переходе на них и далее сохраняют состояние.
  late final List<Widget?> _mountedPages;

  Widget _buildTabAt(int idx) {
    return switch (idx) {
      0 => RecipesScreen(
          onOpenDrawer: _openDrawer,
          onAddPressed: () => _showAddActionSheet(context),
        ),
      1 => DiscoverScreen(onOpenDrawer: _openDrawer),
      2 => ShoppingListScreen(onOpenDrawer: _openDrawer),
      3 => NotesScreen(onOpenDrawer: _openDrawer),
      _ => CalendarScreen(onOpenDrawer: _openDrawer),
    };
  }

  void _selectTab(int idx) {
    ScaffoldMessenger.of(context).clearSnackBars();
    _mountedPages[idx] ??= _buildTabAt(idx);
    setState(() => _selectedIndex = idx);
  }

  @override
  void initState() {
    super.initState();
    _mountedPages = List<Widget?>.filled(5, null);
    _mountedPages[0] = _buildTabAt(0);

    _shareIntentService.initialize();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final timerProvider = context.read<TimerProvider>();
      _timerDoneSub = timerProvider.onTimerFinished.listen((timer) {
        if (!mounted) return;
        final s = AppStrings.read(context);
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
            content: Row(
              children: [
                Icon(
                  Icons.alarm_on_rounded,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.timerFinishedSnack(timer.label, timer.recipeTitle),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: s.done,
              onPressed: () => timerProvider.removeTimer(timer.id),
            ),
          ),
        );
      });

      // Подписка на «Поделиться → ChefBook» и прямое открытие `.chefcard` / `.chefbook`
      _shareIntentSub =
          _shareIntentService.sharedTextStream.listen(_handleIncomingShare);
      _shareFileSub =
          _shareIntentService.sharedFileStream.listen(_handleIncomingFile);
      unawaited(_checkInitialShareIntents());

      // На Web PWA: автооткрытие живой ссылки «ИЗИ, лови!» (`/#import=<token>` или `#r=<token>`)
      if (kIsWeb) {
        final webCard = ViralShareCodec.tryDecode(Uri.base.toString());
        if (webCard != null && mounted) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipePreviewScreen.fromChefCard(card: webCard),
            ),
          );
        }
      }

      // Отложенные фоновые задачи старта (+1.8 сек), чтобы первый кадр и скролл шли без микрофризов
      _startupBgTimer = Timer(const Duration(milliseconds: 1800), () {
        if (!mounted) return;
        final appProvider = context.read<AppProvider>();
        if (appProvider.settings.autoCheckUpdates) {
          unawaited(appProvider.checkForUpdates(silent: true));
        }
        unawaited(appProvider.syncWithGoogleDriveSilentlyOnStartup());
      });
    });
  }

  Future<void> _checkInitialShareIntents() async {
    final initialFile = await _shareIntentService.getInitialSharedFileContent();
    if (initialFile != null && mounted) {
      await _handleIncomingFile(initialFile);
      return;
    }
    final initialText = await _shareIntentService.getInitialSharedText();
    if (initialText != null && mounted) {
      _handleIncomingShare(initialText);
    }
  }

  Future<void> _handleIncomingFile(String rawContent) async {
    if (!mounted) return;
    final card = RecipeCardPayload.tryParse(rawContent);
    if (card != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipePreviewScreen.fromChefCard(card: card),
        ),
      );
      return;
    }

    // Если открыт полный бэкап `.chefbook` / `.json`
    final provider = context.read<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    await SyncScreen.askFriendlyMergeAndImport(context, provider, rawContent, s);
  }

  void _handleIncomingShare(String sharedText) {
    if (!mounted) return;
    final card = RecipeCardPayload.tryParse(sharedText) ??
        ViralShareCodec.tryDecode(sharedText);
    if (card != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipePreviewScreen.fromChefCard(card: card),
        ),
      );
      return;
    }
    final extractedUrl = ShareIntentService.extractFirstUrl(sharedText);
    if (extractedUrl != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ImportSearchScreen(
            initialTab: 0,
            initialUrl: extractedUrl,
            autoStartImport: true,
          ),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ImportSearchScreen(
            initialTab: 1,
            initialRawText: sharedText,
            autoStartImport: true,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _startupBgTimer?.cancel();
    _timerDoneSub?.cancel();
    _shareIntentSub?.cancel();
    _shareFileSub?.cancel();
    _shareIntentService.dispose();
    super.dispose();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openCloudBackup() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SyncScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = AppStrings.of(context);

    return Scaffold(
      key: _scaffoldKey,
      drawer: ChefDrawer(
        onOpenSyncTab: _openCloudBackup,
        onOpenHistory: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
        ),
        onOpenAdvancedFilters: () {
          setState(() => _selectedIndex = 0);
          RecipesScreen.showAdvancedFiltersSheet(context);
        },
        onOpenCategories: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CategoriesTagsScreen()),
        ),
        onOpenNutritionDb: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NutritionDbScreen()),
        ),
        onOpenSettings: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        ),
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              heroTag: 'add_recipe_fab',
              onPressed: () => _showAddActionSheet(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(s.add),
            )
          : null,
      body: Row(
        children: [
          if (isWide) ...[
            Selector<AppProvider, ({int shoppingBadge, bool hasUpdate})>(
              selector: (_, p) => (
                shoppingBadge: p.uncheckedShoppingCount,
                hasUpdate: p.availableUpdate != null,
              ),
              builder: (context, navState, _) => NavigationRail(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _selectTab,
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: Column(
                    children: [
                      const ChefBrandLogo(size: 44, borderRadius: 12),
                      const SizedBox(height: 12),
                      FloatingActionButton.small(
                        heroTag: 'rail_add_fab',
                        tooltip: s.addRecipeTooltip,
                        onPressed: () => _showAddActionSheet(context),
                        child: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: s.switchLanguageTooltip,
                            icon: Text(
                              s.localeCode.toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                              ),
                            ),
                            onPressed: () =>
                                context.read<AppProvider>().toggleLocaleQuick(),
                          ),
                          IconButton(
                            tooltip: isDark ? s.lightTheme : s.darkTheme,
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_rounded,
                              color: cs.primary,
                            ),
                            onPressed: () =>
                                context.read<AppProvider>().toggleThemeQuick(),
                          ),
                          IconButton(
                            tooltip: s.settings,
                            icon: Badge(
                              isLabelVisible: navState.hasUpdate,
                              backgroundColor: cs.primary,
                              smallSize: 8,
                              child: const Icon(Icons.settings_outlined),
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                destinations: [
                  NavigationRailDestination(
                    icon: const Icon(Icons.menu_book_outlined),
                    selectedIcon: const Icon(Icons.menu_book_rounded),
                    label: Text(s.tabRecipes),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.explore_outlined),
                    selectedIcon: const Icon(Icons.explore_rounded),
                    label: Text(s.tabDiscover),
                  ),
                  NavigationRailDestination(
                    icon: Badge(
                      isLabelVisible: navState.shoppingBadge > 0,
                      label: Text('${navState.shoppingBadge}'),
                      child: const Icon(Icons.shopping_cart_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: navState.shoppingBadge > 0,
                      label: Text('${navState.shoppingBadge}'),
                      child: const Icon(Icons.shopping_cart_rounded),
                    ),
                    label: Text(s.tabShopping),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.sticky_note_2_outlined),
                    selectedIcon: const Icon(Icons.sticky_note_2_rounded),
                    label: Text(s.tabNotes),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.calendar_month_outlined),
                    selectedIcon: const Icon(Icons.calendar_month_rounded),
                    label: Text(s.tabCalendar),
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: [
                      for (var i = 0; i < _mountedPages.length; i++)
                        _mountedPages[i] ?? const SizedBox.shrink(),
                    ],
                  ),
                ),
                if (isWide) const ActiveTimerBar(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ActiveTimerBar(),
                Selector<AppProvider, int>(
                  selector: (_, p) => p.uncheckedShoppingCount,
                  builder: (context, shoppingBadge, _) => NavigationBar(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _selectTab,
                    destinations: [
                      NavigationDestination(
                        icon: const Icon(Icons.menu_book_outlined),
                        selectedIcon: const Icon(Icons.menu_book_rounded),
                        label: s.tabRecipes,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.explore_outlined),
                        selectedIcon: const Icon(Icons.explore_rounded),
                        label: s.tabDiscover,
                      ),
                      NavigationDestination(
                        icon: Badge(
                          isLabelVisible: shoppingBadge > 0,
                          label: Text('$shoppingBadge'),
                          child: const Icon(Icons.shopping_cart_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: shoppingBadge > 0,
                          label: Text('$shoppingBadge'),
                          child: const Icon(Icons.shopping_cart_rounded),
                        ),
                        label: s.tabShopping,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.sticky_note_2_outlined),
                        selectedIcon: const Icon(Icons.sticky_note_2_rounded),
                        label: s.tabNotes,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.calendar_month_outlined),
                        selectedIcon: const Icon(Icons.calendar_month_rounded),
                        label: s.tabCalendar,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _showAddActionSheet(BuildContext context) {
    final s = AppStrings.read(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final settings = context.read<AppProvider>().settings;
    final isVoicePro = settings.voiceRecognitionMode.isAiPro;
    final isProMode = settings.isProMode;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.addToChefBook,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _AddOptionTile(
                icon: Icons.edit_document,
                iconBg: cs.primaryContainer,
                iconColor: cs.onPrimaryContainer,
                title: s.addManualTitle,
                subtitle: s.addManualSubtitle,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RecipeEditorScreen(),
                    ),
                  );
                },
              ),
              if (isProMode) ...[
                const SizedBox(height: 8),
                _AddOptionTile(
                  icon: Icons.layers_rounded,
                  iconBg: sem.prepBadgeBg,
                  iconColor: sem.prepBadge,
                  title: s.addPrepTitle,
                  subtitle: s.addPrepSubtitle,
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const RecipeEditorScreen(startAsPrep: true),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 8),
              _AddOptionTile(
                icon: Icons.mic_rounded,
                iconBg: isVoicePro ? cs.tertiaryContainer : cs.primaryContainer,
                iconColor: isVoicePro
                    ? cs.onTertiaryContainer
                    : cs.onPrimaryContainer,
                title: s.addVoiceRecipeTitle,
                subtitle: isVoicePro
                    ? s.addVoiceRecipeSubtitlePro
                    : s.addVoiceRecipeSubtitleFree,
                onTap: () {
                  Navigator.pop(ctx);
                  VoiceDictationSheet.showForRecipe(context);
                },
              ),
              const SizedBox(height: 8),
              _AddOptionTile(
                key: const Key('add_photo_scan_tile'),
                icon: Icons.document_scanner_rounded,
                iconBg: cs.tertiaryContainer,
                iconColor: cs.onTertiaryContainer,
                title: s.isEn
                    ? 'Photo recipe scanner'
                    : 'Сканер фото рецепта',
                subtitle: s.isEn
                    ? 'Cookbook page, note, or TikTok screenshot'
                    : 'Книга, тетрадка или скриншот из TikTok/Reels',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ImportSearchScreen(initialTab: 3),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _AddOptionTile(
                icon: Icons.link_rounded,
                iconBg: cs.secondaryContainer,
                iconColor: cs.onSecondaryContainer,
                title: s.addImportUrlTitle,
                subtitle: s.isEn
                    ? 'TikTok, Reels, YouTube Shorts & recipe websites'
                    : 'TikTok, Reels, YouTube Shorts и кулинарные сайты',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ImportSearchScreen(initialTab: 0),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _AddOptionTile(
                icon: Icons.public_rounded,
                iconBg: cs.surfaceContainerHigh,
                iconColor: cs.primary,
                title: s.addSearchOnlineTitle,
                subtitle: s.addSearchOnlineSubtitle,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ImportSearchScreen(initialTab: 2),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AddOptionTile({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          ),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
