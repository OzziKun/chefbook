import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/recipe.dart';
import '../theme/chef_theme.dart';

/// Универсальная обложка рецепта: Base64-фото (с LRU-кэшем декодирования) -> URL-фото -> 1 из 6 градиентов
class RecipeCover extends StatelessWidget {
  static const int _maxCacheEntries = 250;
  static final LinkedHashMap<String, Uint8List> _decodedBytesCache =
      LinkedHashMap<String, Uint8List>();

  final Recipe recipe;
  final double iconSize;
  final BorderRadius? borderRadius;
  final int? cacheWidth;

  const RecipeCover({
    super.key,
    required this.recipe,
    this.iconSize = 48,
    this.borderRadius,
    this.cacheWidth,
  });

  static Uint8List? _decodeCachedBase64(
    String recipeId,
    int updatedAtMs,
    String base64Data,
  ) {
    final key = '${recipeId}_${updatedAtMs}_${base64Data.length}';
    final existing = _decodedBytesCache.remove(key);
    if (existing != null) {
      // Refresh LRU order
      _decodedBytesCache[key] = existing;
      return existing;
    }
    try {
      final decoded = base64Decode(base64Data);
      if (_decodedBytesCache.length >= _maxCacheEntries) {
        _decodedBytesCache.remove(_decodedBytesCache.keys.first);
      }
      _decodedBytesCache[key] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = _buildMedia();
    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: child,
      );
    }
    return child;
  }

  Widget _buildMedia() {
    if (recipe.photoBase64 != null && recipe.photoBase64!.isNotEmpty) {
      final bytes = _decodeCachedBase64(
        recipe.id,
        recipe.updatedAt.millisecondsSinceEpoch,
        recipe.photoBase64!,
      );
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _buildGradientPlaceholder(),
        );
      }
    }

    final rawUrl = recipe.photoUrl?.trim();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      if (rawUrl.startsWith('asset:')) {
        final assetPath = rawUrl.substring('asset:'.length).trim();
        if (assetPath.isNotEmpty) {
          return Image.asset(
            assetPath,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: cacheWidth,
            errorBuilder: (_, _, _) => _buildGradientPlaceholder(),
          );
        }
      }

      if (rawUrl.startsWith('label:')) {
        return _buildChefLabelCover(rawUrl);
      }

      return Image.network(
        rawUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) => _buildGradientPlaceholder(),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              _buildGradientPlaceholder(),
              Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return _buildGradientPlaceholder();
  }

  /// Офлайн «Шеф-этикетка» (`label:<style>:<hexColor>`, 0 КБ в бэкапе)
  Widget _buildChefLabelCover(String spec) {
    final parts = spec.split(':');
    final style = parts.length >= 2 ? parts[1].toLowerCase() : 'bottle';
    final hexRaw = parts.length >= 3 ? parts[2].replaceAll('#', '') : 'D9542A';
    final parsed = int.tryParse(
          hexRaw.length == 6 ? 'FF$hexRaw' : hexRaw,
          radix: 16,
        ) ??
        0xFFD9542A;
    final baseColor = Color(parsed);
    final darker = Color.lerp(baseColor, const Color(0xFF141418), 0.34) ?? baseColor;

    final IconData vesselIcon = switch (style) {
      'bottle' => Icons.liquor_rounded,
      'jar' => Icons.inventory_2_rounded,
      'sauce' => Icons.soup_kitchen_rounded,
      'pan' => Icons.local_fire_department_rounded,
      'dessert' => Icons.cake_rounded,
      'plate' => Icons.dinner_dining_rounded,
      'ramen' => Icons.ramen_dining_rounded,
      'fish' => Icons.set_meal_rounded,
      'bakery' => Icons.bakery_dining_rounded,
      'herb' => Icons.eco_rounded,
      'drink' => Icons.local_cafe_rounded,
      'icecream' => Icons.icecream_rounded,
      _ => Icons.liquor_rounded,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 110 || constraints.maxHeight < 110;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [baseColor, darker],
            ),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(compact ? 6 : 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    vesselIcon,
                    size: compact ? 28 : (iconSize * 0.92).clamp(32.0, 56.0),
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDFBF7).withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFF1D1B20).withValues(alpha: 0.14),
                        ),
                      ),
                      child: Text(
                        recipe.title,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D1B20),
                          height: 1.15,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGradientPlaceholder() {
    final colorIdx = recipe.placeholderColorIndex >= 0
        ? recipe.placeholderColorIndex
        : recipe.id.hashCode.abs() % ChefCardGradients.presets.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: ChefCardGradients.byIndex(colorIdx),
      ),
      child: Center(
        child: Icon(
          recipe.isPrep
              ? Icons.layers_rounded
              : Icons.restaurant_rounded,
          size: iconSize,
          color: Colors.white.withValues(alpha: 0.44),
        ),
      ),
    );
  }
}

/// Компактный бирюзовый бейдж «ЗАГОТОВКА» / «PREP» поверх фото или в списке
class PrepBadge extends StatelessWidget {
  final bool overlayStyle;
  final String? label;

  const PrepBadge({
    super.key,
    this.overlayStyle = true,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final sem = ChefSemanticColors.of(context);
    final text = label ?? AppStrings.of(context).prepBadge;
    if (overlayStyle) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
        decoration: BoxDecoration(
          color: const Color(0xE0133432),
          borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
          border: Border.all(
            color: ChefPalette.tealPrepDark.withValues(alpha: 0.9),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.layers_rounded,
              size: 11,
              color: Color(0xFF5EEAD4),
            ),
            const SizedBox(width: 4),
            Text(
              text,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.55,
                color: Color(0xFF5EEAD4),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: sem.prepBadgeBg,
        borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.layers_rounded, size: 11, color: sem.prepBadge),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: sem.prepBadge,
            ),
          ),
        ],
      ),
    );
  }
}
