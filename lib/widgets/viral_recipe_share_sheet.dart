import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_strings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/file_export_helper.dart';
import '../utils/formatters.dart';
import '../utils/viral_share_codec.dart';
import 'recipe_cover.dart';

enum _CardAspect { stories916, post45 }

enum _CardThemeStyle { darkRestaurant, lightMinimal, warmTerracotta }

/// Виральная шторка «ИЗИ, лови!» — в 1 тап делает:
/// 1) Готовую PNG-карточку для Instagram Stories (9:16) или Поста (4:5)
/// 2) Короткую живую веб-ссылку `/chefbook/r/#r=...`, открывающуюся без приложения
class ViralRecipeShareSheet extends StatefulWidget {
  final Recipe recipe;
  final double scaleFactor;
  final Uint8List? overridePhotoBytes;

  const ViralRecipeShareSheet({
    super.key,
    required this.recipe,
    this.scaleFactor = 1.0,
    this.overridePhotoBytes,
  });

  static Future<void> show(
    BuildContext context, {
    required Recipe recipe,
    double scaleFactor = 1.0,
    Uint8List? overridePhotoBytes,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ViralRecipeShareSheet(
        recipe: recipe,
        scaleFactor: scaleFactor,
        overridePhotoBytes: overridePhotoBytes,
      ),
    );
  }

  @override
  State<ViralRecipeShareSheet> createState() => _ViralRecipeShareSheetState();
}

class _ViralRecipeShareSheetState extends State<ViralRecipeShareSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  _CardAspect _aspect = _CardAspect.stories916;
  _CardThemeStyle _themeStyle = _CardThemeStyle.darkRestaurant;
  bool _isExporting = false;

  String _shareUrl(AppProvider provider) => ViralShareCodec.buildShareUrl(
        widget.recipe,
        chefName: provider.effectiveChefName,
      );

  Future<void> _exportAndShareImage(AppProvider provider, AppStrings s) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Preview not ready');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError('Failed to encode PNG');
      }
      final pngBytes = byteData.buffer.asUint8List();
      final slug = widget.recipe.title
          .trim()
          .replaceAll(RegExp(r'[^\w\u0400-\u04FF-]+'), '_');
      final url = _shareUrl(provider);
      await exportBinaryImageOrShare(
        filename: 'ChefBook_${slug.isEmpty ? 'recipe' : slug}.png',
        pngBytes: pngBytes,
        shareText: s.isEn
            ? 'Easy, catch the recipe for ${widget.recipe.title}: $url'
            : 'ИЗИ, лови рецепт «${widget.recipe.title}»: $url',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isEn ? 'Could not export card: $e' : 'Ошибка экспорта карточки: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _shareLiveLink(AppProvider provider, AppStrings s) async {
    final url = _shareUrl(provider);
    final text = s.isEn
        ? 'Easy, catch my recipe "${widget.recipe.title}" ✨\nOpen & scale servings right in your browser:\n$url'
        : 'ИЗИ, лови рецепт «${widget.recipe.title}» ✨\nОткрывается прямо в браузере (с пересчётом порций и таймерами):\n$url';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: widget.recipe.title),
      );
    } catch (_) {
      await _copyLink(provider, s);
    }
  }

  Future<void> _copyLink(AppProvider provider, AppStrings s) async {
    final url = _shareUrl(provider);
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.isEn
              ? 'Live recipe link copied!'
              : 'Живая ссылка на рецепт скопирована!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Icon(Icons.rocket_launch_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.isEn ? 'Easy, catch! Share card' : 'ИЗИ, лови! Поделиться',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<_CardAspect>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: _CardAspect.stories916,
                        label: Text(s.isEn ? '9:16 Story' : '9:16 Stories'),
                      ),
                      ButtonSegment(
                        value: _CardAspect.post45,
                        label: Text(s.isEn ? '4:5 Post' : '4:5 Пост'),
                      ),
                    ],
                    selected: {_aspect},
                    onSelectionChanged: (sel) =>
                        setState(() => _aspect = sel.first),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(s.isEn ? 'Dark Bistro' : 'Тёмный ресторан'),
                  selected: _themeStyle == _CardThemeStyle.darkRestaurant,
                  onSelected: (_) => setState(
                    () => _themeStyle = _CardThemeStyle.darkRestaurant,
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(s.isEn ? 'Light Minimal' : 'Светлый минимализм'),
                  selected: _themeStyle == _CardThemeStyle.lightMinimal,
                  onSelected: (_) => setState(
                    () => _themeStyle = _CardThemeStyle.lightMinimal,
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(s.isEn ? 'Warm Terracotta' : 'Тёплый терракот'),
                  selected: _themeStyle == _CardThemeStyle.warmTerracotta,
                  onSelected: (_) => setState(
                    () => _themeStyle = _CardThemeStyle.warmTerracotta,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: RepaintBoundary(
                  key: _cardBoundaryKey,
                  child: _buildStoryCard(provider, s),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    key: const Key('share_story_png_btn'),
                    onPressed: _isExporting
                        ? null
                        : () => _exportAndShareImage(provider, s),
                    icon: _isExporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.photo_camera_front_rounded),
                    label: Text(
                      s.isEn
                          ? 'Share card for Instagram / Stories'
                          : 'Карточка для Инсты / Stories',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const Key('share_live_link_btn'),
                          onPressed: () => _shareLiveLink(provider, s),
                          icon: const Icon(Icons.bolt_rounded, size: 18),
                          label: Text(
                            s.isEn ? 'Easy, catch! Link' : 'Живая ссылка',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        key: const Key('copy_live_link_btn'),
                        onPressed: () => _copyLink(provider, s),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(s.isEn ? 'Copy' : 'Копировать'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoryCard(AppProvider provider, AppStrings s) {
    final isStories = _aspect == _CardAspect.stories916;
    final ratio = isStories ? (9 / 16) : (4 / 5);
    final width = 300.0;
    final height = width / ratio;

    final Color bg;
    final Color fg;
    final Color muted;
    final Color accent;
    switch (_themeStyle) {
      case _CardThemeStyle.darkRestaurant:
        bg = const Color(0xFF141418);
        fg = const Color(0xFFF6F4F0);
        muted = const Color(0xFFB5B0BE);
        accent = const Color(0xFFF06A3E);
      case _CardThemeStyle.lightMinimal:
        bg = const Color(0xFFFDFBF7);
        fg = const Color(0xFF1A1816);
        muted = const Color(0xFF6B655E);
        accent = const Color(0xFFD9542A);
      case _CardThemeStyle.warmTerracotta:
        bg = const Color(0xFF8C2D19);
        fg = const Color(0xFFFFF8F2);
        muted = const Color(0xFFF7D5C4);
        accent = const Color(0xFFFBBF24);
    }

    final totalMin =
        widget.recipe.prepTimeMinutes + widget.recipe.cookTimeMinutes;
    final scaledServings = (widget.recipe.servings * widget.scaleFactor)
        .clamp(1, 200)
        .round();
    final maxIngs = isStories ? 7 : 5;
    final topIngs = widget.recipe.ingredients.take(maxIngs).toList();
    final chefName = provider.effectiveChefName;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height * (isStories ? 0.44 : 0.46),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.overridePhotoBytes != null)
                  Image.memory(
                    widget.overridePhotoBytes!,
                    fit: BoxFit.cover,
                  )
                else
                  RecipeCover(
                    recipe: widget.recipe,
                    iconSize: 48,
                    cacheWidth: 900,
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Colors.transparent,
                        Color(0xA6000000),
                      ],
                      stops: [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xAA000000),
                      borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
                    ),
                    child: const Text(
                      'ChefBook',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (totalMin > 0)
                        _CardPill(
                          label: '$totalMin ${s.isEn ? 'min' : 'мин'}',
                        ),
                      _CardPill(
                        label: '$scaledServings ${s.isEn ? 'serv.' : 'порц.'}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.recipe.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: isStories ? 19 : 17,
                      fontWeight: FontWeight.w800,
                      height: 1.18,
                    ),
                  ),
                  if (chefName.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      s.isEn ? 'by $chefName' : 'Рецепт от $chefName',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final ing in topIngs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    ing.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  ing.amount > 0
                                      ? '${ChefFormatters.formatNumber(ing.amount * widget.scaleFactor)} ${ing.unit}'
                                      : ing.unit,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (widget.recipe.ingredients.length > maxIngs)
                          Text(
                            s.isEn
                                ? '+ ${widget.recipe.ingredients.length - maxIngs} more inside'
                                : '+ ещё ${widget.recipe.ingredients.length - maxIngs} в карточке',
                            style: TextStyle(
                              color: muted,
                              fontSize: 10.5,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.isEn
                            ? 'Cooked with ChefBook ✨'
                            : 'Готовлю с ChefBook ✨',
                        style: TextStyle(
                          color: muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        s.isEn ? 'Full recipe →' : 'Весь рецепт →',
                        style: TextStyle(
                          color: accent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardPill extends StatelessWidget {
  final String label;

  const _CardPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xAA000000),
        borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
