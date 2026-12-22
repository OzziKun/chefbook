import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/studio_food_filter_engine.dart';
import 'ai_credits_badge.dart';
import 'viral_recipe_share_sheet.dart';

/// ИИ-фото студия для готового блюда («До / После»):
/// 3 реальные сцены (Ресторан / Белый фон ТТК / Instagram), 4 формата
/// (1:1, 4:5, 9:16, 16:9) и бесплатный движок FLUX.2 Klein 4B через Worker.
class FoodPhotoStudioSheet extends StatefulWidget {
  final Recipe? recipe;
  final Uint8List? initialBytes;
  final bool returnEnhancedBytes;
  final double scaleFactor;

  const FoodPhotoStudioSheet({
    super.key,
    this.recipe,
    this.initialBytes,
    this.returnEnhancedBytes = false,
    this.scaleFactor = 1.0,
  });

  static Future<Uint8List?> show(
    BuildContext context, {
    Recipe? recipe,
    Uint8List? initialBytes,
    bool returnEnhancedBytes = false,
    double scaleFactor = 1.0,
  }) {
    return showModalBottomSheet<Uint8List>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FoodPhotoStudioSheet(
        recipe: recipe,
        initialBytes: initialBytes,
        returnEnhancedBytes: returnEnhancedBytes,
        scaleFactor: scaleFactor,
      ),
    );
  }

  @override
  State<FoodPhotoStudioSheet> createState() => _FoodPhotoStudioSheetState();
}

class _FoodPhotoStudioSheetState extends State<FoodPhotoStudioSheet> {
  Uint8List? _sourceBytes;
  Uint8List? _aiEnhancedBytes;
  String _mimeType = 'image/jpeg';
  StudioPhotoStyle _selectedStyle = StudioPhotoStyle.restaurant;
  StudioAspectRatio _selectedAspectRatio = StudioAspectRatio.portrait4x5;
  bool _userPickedAspectRatio = false;
  double _splitFraction = 0.5;
  bool _isEnhancing = false;
  bool _isSaving = false;
  String? _studioNote;
  bool _studioIsError = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialBytes != null && widget.initialBytes!.isNotEmpty) {
      _sourceBytes = widget.initialBytes;
    } else if (widget.recipe?.photoBase64 != null &&
        widget.recipe!.photoBase64!.isNotEmpty) {
      try {
        _sourceBytes = base64Decode(widget.recipe!.photoBase64!);
      } catch (_) {}
    }
  }

  void _selectStyle(StudioPhotoStyle style) {
    setState(() {
      _selectedStyle = style;
      if (!_userPickedAspectRatio) {
        _selectedAspectRatio = style == StudioPhotoStyle.whiteTtk
            ? StudioAspectRatio.square1x1
            : StudioAspectRatio.portrait4x5;
      }
      _studioNote = null;
      _studioIsError = false;
    });
  }

  void _selectAspectRatio(StudioAspectRatio ratio) {
    setState(() {
      _selectedAspectRatio = ratio;
      _userPickedAspectRatio = true;
      _studioNote = null;
      _studioIsError = false;
    });
  }

  Future<void> _pickPhoto(ImageSource source, AppStrings s) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final lower = file.name.toLowerCase();
      if (!mounted) return;
      setState(() {
        _sourceBytes = bytes;
        _aiEnhancedBytes = null;
        _mimeType = lower.endsWith('.png')
            ? 'image/png'
            : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
        _studioNote = null;
        _studioIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isEn ? 'Failed to pick photo: $e' : 'Не удалось выбрать фото: $e',
          ),
        ),
      );
    }
  }

  Future<void> _enhanceWithAi(AppProvider provider, AppStrings s) async {
    if (_sourceBytes == null || _isEnhancing) return;
    if (!provider.settings.hasEffectiveAiAccess) {
      setState(() {
        _studioIsError = true;
        _studioNote = s.isEn
            ? 'Free AI trial credits used up (0/${AppSettings.defaultFreeAiCredits}). Reset counter in Settings or add your own API key.'
            : 'Бесплатные AI-запросы закончились (0/${AppSettings.defaultFreeAiCredits}). Сбросьте счётчик в Настройках или добавьте свой ключ.';
      });
      return;
    }
    setState(() {
      _isEnhancing = true;
      _studioNote = null;
      _studioIsError = false;
    });
    final res = await provider.aiService.enhanceDishPhotoStudio(
      base64Image: base64Encode(_sourceBytes!),
      mimeType: _mimeType,
      settings: provider.settings,
      style: _selectedStyle,
      aspectRatio: _selectedAspectRatio,
    );
    if (!mounted) return;
    final succeeded = res.generatedImageBytes != null;
    if (succeeded) {
      await provider.consumeFreeAiCreditIfNeeded();
      if (!mounted) return;
    }
    setState(() {
      _isEnhancing = false;
      if (res.generatedImageBytes != null) {
        _aiEnhancedBytes = res.generatedImageBytes;
        _studioIsError = false;
        _studioNote = res.studioNote;
      } else {
        _studioIsError = true;
        _studioNote = res.error ??
            (s.isEn
                ? 'Could not generate studio photo.'
                : 'Не удалось создать студийное фото.');
      }
    });
  }

  Future<Uint8List?> _renderFinalBytes() async {
    if (_sourceBytes == null) return null;
    return _aiEnhancedBytes ?? _sourceBytes;
  }

  Future<void> _saveAsCover(AppProvider provider, AppStrings s) async {
    if (_sourceBytes == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final finalBytes = await _renderFinalBytes();
      if (finalBytes == null || !mounted) return;
      if (widget.returnEnhancedBytes) {
        Navigator.pop(context, finalBytes);
        return;
      }
      if (widget.recipe != null) {
        await provider.saveRecipe(
          widget.recipe!.copyWith(
            photoBase64: base64Encode(finalBytes),
            clearPhotoUrl: true,
          ),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.isEn
                  ? 'Studio photo saved as recipe cover!'
                  : 'Фото сохранено как обложка рецепта!',
            ),
          ),
        );
      }
      Navigator.pop(context, finalBytes);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _openViralShare(AppStrings s) async {
    if (widget.recipe == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final finalBytes = await _renderFinalBytes();
      if (!mounted) return;
      await ViralRecipeShareSheet.show(
        context,
        recipe: widget.recipe!,
        scaleFactor: widget.scaleFactor,
        overridePhotoBytes: finalBytes,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.90,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.isEn ? 'AI Photo Studio' : 'ИИ-фото студия',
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
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_sourceBytes == null)
                    Container(
                      height: 250,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.photo_camera_outlined,
                            size: 52,
                            color: cs.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.isEn
                                ? 'Snap your dish or choose a photo'
                                : 'Снимите блюдо или выберите фото',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (!kIsWeb)
                                FilledButton.icon(
                                  onPressed: () =>
                                      _pickPhoto(ImageSource.camera, s),
                                  icon: const Icon(Icons.camera_alt_rounded),
                                  label: Text(s.camera),
                                ),
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    _pickPhoto(ImageSource.gallery, s),
                                icon: const Icon(Icons.photo_library_rounded),
                                label: Text(s.galleryFile),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _StudioPreview(
                      sourceBytes: _sourceBytes!,
                      aiEnhancedBytes: _aiEnhancedBytes,
                      aspectRatio: _selectedAspectRatio,
                      splitFraction: _splitFraction,
                      beforeLabel: s.isEn ? 'Before' : 'До',
                      afterLabel: s.isEn ? 'After' : 'После',
                      onSplitChanged: (v) => setState(() => _splitFraction = v),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (!kIsWeb)
                          TextButton.icon(
                            onPressed: () => _pickPhoto(ImageSource.camera, s),
                            icon: const Icon(Icons.camera_alt_outlined, size: 16),
                            label: Text(s.camera),
                          ),
                        TextButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery, s),
                          icon: const Icon(Icons.photo_library_outlined, size: 16),
                          label: Text(s.isEn ? 'Replace photo' : 'Другое фото'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.isEn ? 'Scene style' : 'Стиль сцены',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final style in StudioPhotoStyle.values)
                          ChoiceChip(
                            key: Key('studio_style_${style.apiValue}'),
                            label: Text(
                              '${style.iconLabel} ${style.label(isEn: s.isEn)}',
                            ),
                            selected: _selectedStyle == style,
                            onSelected: (_) => _selectStyle(style),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedStyle.subtitle(isEn: s.isEn),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.isEn ? 'Format' : 'Формат',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final ratio in StudioAspectRatio.values)
                          ChoiceChip(
                            key: Key('studio_ratio_${ratio.apiValue.replaceAll(':', 'x')}'),
                            label: Text(ratio.label(isEn: s.isEn)),
                            selected: _selectedAspectRatio == ratio,
                            onSelected: (_) => _selectAspectRatio(ratio),
                          ),
                      ],
                    ),
                    if (provider.settings.isUsingTrialAiCredits) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AiCreditsBadge(
                          settings: provider.settings,
                          compact: true,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('ai_enhance_photo_btn'),
                      onPressed: _isEnhancing
                          ? null
                          : () => _enhanceWithAi(provider, s),
                      icon: _isEnhancing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 20),
                      label: Text(
                        _isEnhancing
                            ? (s.isEn
                                ? 'Creating photo (~10s)...'
                                : 'Создаём фото (~10 сек)...')
                            : (s.isEn
                                ? 'Create studio photo'
                                : 'Создать студийное фото'),
                      ),
                    ),
                    if (_studioNote != null && _studioNote!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _studioIsError
                              ? cs.errorContainer
                              : cs.secondaryContainer.withValues(alpha: 0.6),
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusSm),
                        ),
                        child: Text(
                          _studioNote!,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: _studioIsError
                                    ? cs.onErrorContainer
                                    : cs.onSecondaryContainer,
                              ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (_sourceBytes != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('save_enhanced_cover_btn'),
                      onPressed: _isSaving
                          ? null
                          : () => _saveAsCover(provider, s),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        s.isEn
                            ? 'Use as recipe cover'
                            : 'Сделать обложкой рецепта',
                      ),
                    ),
                    if (widget.recipe != null) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('studio_open_viral_share_btn'),
                        onPressed:
                            _isSaving ? null : () => _openViralShare(s),
                        icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                        label: Text(
                          s.isEn
                              ? 'Post to Instagram / Easy, catch!'
                              : 'Пост в Инсту / ИЗИ, лови!',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudioPreview extends StatelessWidget {
  final Uint8List sourceBytes;
  final Uint8List? aiEnhancedBytes;
  final StudioAspectRatio aspectRatio;
  final double splitFraction;
  final String beforeLabel;
  final String afterLabel;
  final ValueChanged<double> onSplitChanged;

  const _StudioPreview({
    required this.sourceBytes,
    required this.aiEnhancedBytes,
    required this.aspectRatio,
    required this.splitFraction,
    required this.beforeLabel,
    required this.afterLabel,
    required this.onSplitChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 280,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
      ),
      child: AspectRatio(
        aspectRatio: aspectRatio.ratio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final dividerX =
                (width * splitFraction).clamp(16.0, (width - 16.0).clamp(16.0, width));

            if (aiEnhancedBytes == null) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(sourceBytes, fit: BoxFit.cover),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: _LabelBadge(
                        text: aspectRatio.shortLabel,
                        highlight: true,
                      ),
                    ),
                  ],
                ),
              );
            }

            return GestureDetector(
              onHorizontalDragUpdate: (d) {
                final next = (d.localPosition.dx / width).clamp(0.05, 0.95);
                onSplitChanged(next);
              },
              onTapDown: (d) {
                final next = (d.localPosition.dx / width).clamp(0.05, 0.95);
                onSplitChanged(next);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(aiEnhancedBytes!, fit: BoxFit.cover),
                    ClipRect(
                      clipper: _LeftSplitClipper(splitFraction),
                      child: Image.memory(sourceBytes, fit: BoxFit.cover),
                    ),
                    Positioned(
                      left: dividerX - 1.5,
                      top: 0,
                      bottom: 0,
                      child: Container(width: 3, color: Colors.white),
                    ),
                    Positioned(
                      left: dividerX - 16,
                      top: height / 2 - 16,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x55000000),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.compare_arrows_rounded,
                          size: 18,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: _LabelBadge(text: beforeLabel),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: _LabelBadge(text: afterLabel, highlight: true),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LeftSplitClipper extends CustomClipper<Rect> {
  final double fraction;

  _LeftSplitClipper(this.fraction);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  }

  @override
  bool shouldReclip(covariant _LeftSplitClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}

class _LabelBadge extends StatelessWidget {
  final String text;
  final bool highlight;

  const _LabelBadge({required this.text, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xCCF06A3E) : const Color(0x99000000),
        borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
