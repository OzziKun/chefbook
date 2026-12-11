import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/recipe.dart';
import '../theme/chef_theme.dart';

/// Универсальная обложка рецепта: Base64-фото (с LRU-кэшем декодирования) -> URL-фото -> 1 из 6 градиентов
class RecipeCover extends StatelessWidget {
  static const int _maxCacheEntries = 60;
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

  static Uint8List? _decodeCachedBase64(String recipeId, String base64Data) {
    final key = '${recipeId}_${base64Data.length}_${base64Data.hashCode}';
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
      final bytes = _decodeCachedBase64(recipe.id, recipe.photoBase64!);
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

    if (recipe.photoUrl != null && recipe.photoUrl!.trim().isNotEmpty) {
      return Image.network(
        recipe.photoUrl!.trim(),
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
