import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Сцена/стиль для генеративной ИИ-фото студии (FLUX / Gemini Image).
enum StudioPhotoStyle {
  restaurant,
  whiteTtk,
  darkInstagram;

  String get apiValue => switch (this) {
        StudioPhotoStyle.restaurant => 'restaurant',
        StudioPhotoStyle.whiteTtk => 'white_ttk',
        StudioPhotoStyle.darkInstagram => 'dark_instagram',
      };

  String get iconLabel => switch (this) {
        StudioPhotoStyle.restaurant => '🍽',
        StudioPhotoStyle.whiteTtk => '📄',
        StudioPhotoStyle.darkInstagram => '🔥',
      };

  String label({required bool isEn}) => switch (this) {
        StudioPhotoStyle.restaurant => isEn ? 'Restaurant' : 'Ресторан',
        StudioPhotoStyle.whiteTtk => isEn ? 'White TTK' : 'Белый фон ТТК',
        StudioPhotoStyle.darkInstagram => 'Instagram',
      };

  String subtitle({required bool isEn}) => switch (this) {
        StudioPhotoStyle.restaurant =>
          isEn ? 'Warm wooden table & soft light' : 'Стол ресторана и мягкий свет',
        StudioPhotoStyle.whiteTtk =>
          isEn ? 'Clean pure white catalog background' : 'Чистый белый фон для техкарты',
        StudioPhotoStyle.darkInstagram =>
          isEn ? 'Moody dark editorial look' : 'Драматичный тёмный стиль',
      };
}

/// Соотношение сторон выходного студийного фото.
enum StudioAspectRatio {
  square1x1,
  portrait4x5,
  stories9x16,
  landscape16x9;

  String get apiValue => switch (this) {
        StudioAspectRatio.square1x1 => '1:1',
        StudioAspectRatio.portrait4x5 => '4:5',
        StudioAspectRatio.stories9x16 => '9:16',
        StudioAspectRatio.landscape16x9 => '16:9',
      };

  String get shortLabel => apiValue;

  double get ratio => switch (this) {
        StudioAspectRatio.square1x1 => 1.0,
        StudioAspectRatio.portrait4x5 => 4.0 / 5.0,
        StudioAspectRatio.stories9x16 => 9.0 / 16.0,
        StudioAspectRatio.landscape16x9 => 16.0 / 9.0,
      };

  String label({required bool isEn}) => switch (this) {
        StudioAspectRatio.square1x1 => isEn ? '1:1 · TTK' : '1:1 · ТТК',
        StudioAspectRatio.portrait4x5 => isEn ? '4:5 · Post' : '4:5 · Пост',
        StudioAspectRatio.stories9x16 => '9:16 · Stories',
        StudioAspectRatio.landscape16x9 => isEn ? '16:9 · Wide' : '16:9 · Гориз.',
      };
}

/// Конфигурация студийной цветокоррекции фото блюда (До / После).
class StudioFoodGradeConfig {
  final String id;
  final String labelRu;
  final String labelEn;
  final double warmth; // -0.4 .. +0.4 (красный+/синий-)
  final double exposure; // -0.3 .. +0.3 (яркость)
  final double contrast; // 0.8 .. 1.45
  final double saturation; // 0.7 .. 1.5
  final double vignette; // 0.0 .. 0.45
  final String? note;

  const StudioFoodGradeConfig({
    required this.id,
    required this.labelRu,
    required this.labelEn,
    this.warmth = 0.0,
    this.exposure = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.vignette = 0.0,
    this.note,
  });

  String label({required bool isEn}) => isEn ? labelEn : labelRu;

  factory StudioFoodGradeConfig.fromJson(
    Map<String, dynamic> json, {
    String? fallbackNote,
  }) {
    double clampNum(dynamic v, double fallback, double min, double max) {
      if (v is num) return v.toDouble().clamp(min, max);
      final parsed = double.tryParse(v?.toString() ?? '');
      return (parsed ?? fallback).clamp(min, max);
    }

    return StudioFoodGradeConfig(
      id: 'ai_custom',
      labelRu: 'ИИ-студия',
      labelEn: 'AI Studio',
      warmth: clampNum(json['warmth'], 0.14, -0.4, 0.4),
      exposure: clampNum(json['exposure'], 0.06, -0.3, 0.3),
      contrast: clampNum(json['contrast'], 1.14, 0.8, 1.45),
      saturation: clampNum(json['saturation'], 1.18, 0.7, 1.5),
      vignette: clampNum(json['vignette'], 0.18, 0.0, 0.45),
      note: json['studioNote']?.toString().trim().isNotEmpty == true
          ? json['studioNote'].toString().trim()
          : fallbackNote,
    );
  }
}

/// Локальный движок студийной обработки фуд-фото:
/// превью 4x5 ColorFilter.matrix и реальный экспорт PNG через `dart:ui` Canvas.
abstract final class StudioFoodFilterEngine {
  static const StudioFoodGradeConfig original = StudioFoodGradeConfig(
    id: 'original',
    labelRu: 'Оригинал',
    labelEn: 'Original',
  );

  static const List<StudioFoodGradeConfig> presets = [
    StudioFoodGradeConfig(
      id: 'warm_restaurant',
      labelRu: 'Ресторанный свет',
      labelEn: 'Warm Restaurant',
      warmth: 0.16,
      exposure: 0.06,
      contrast: 1.15,
      saturation: 1.2,
      vignette: 0.22,
    ),
    StudioFoodGradeConfig(
      id: 'bright_morning',
      labelRu: 'Свежий дневной',
      labelEn: 'Bright Daylight',
      warmth: 0.04,
      exposure: 0.14,
      contrast: 1.08,
      saturation: 1.14,
      vignette: 0.06,
    ),
    StudioFoodGradeConfig(
      id: 'golden_bakery',
      labelRu: 'Золотая выпечка',
      labelEn: 'Golden Bakery',
      warmth: 0.24,
      exposure: 0.05,
      contrast: 1.18,
      saturation: 1.25,
      vignette: 0.18,
    ),
    StudioFoodGradeConfig(
      id: 'moody_gastro',
      labelRu: 'Гастро-драма',
      labelEn: 'Moody Gastro',
      warmth: 0.08,
      exposure: -0.05,
      contrast: 1.28,
      saturation: 1.12,
      vignette: 0.36,
    ),
  ];

  /// Построить 4x5 ColorMatrix для мгновенного превью До / После и экспорта.
  static List<double> buildColorMatrix(StudioFoodGradeConfig c) {
    final contrast = c.contrast;
    final sat = c.saturation;
    final expOffset = c.exposure * 255.0;
    final warmR = c.warmth * 34.0;
    final warmG = c.warmth * 10.0;
    final warmB = -c.warmth * 38.0;

    // Luminance weights (Rec.709)
    const lumR = 0.2126;
    const lumG = 0.7152;
    const lumB = 0.0722;
    final invSat = 1.0 - sat;

    final sr = invSat * lumR;
    final sg = invSat * lumG;
    final sb = invSat * lumB;

    final t = (1.0 - contrast) * 128.0;

    return <double>[
      contrast * (sr + sat), contrast * sg, contrast * sb, 0, t + expOffset + warmR,
      contrast * sr, contrast * (sg + sat), contrast * sb, 0, t + expOffset + warmG,
      contrast * sr, contrast * sg, contrast * (sb + sat), 0, t + expOffset + warmB,
      0, 0, 0, 1, 0,
    ];
  }

  static ColorFilter buildColorFilter(StudioFoodGradeConfig config) {
    return ColorFilter.matrix(buildColorMatrix(config));
  }

  /// Отрендерить финальный PNG с применённой цветокоррекцией и мягкой виньеткой.
  static Future<Uint8List> renderEnhancedPng(
    Uint8List sourceBytes,
    StudioFoodGradeConfig config, {
    int maxDimension = 1280,
  }) async {
    final codec = await ui.instantiateImageCodec(
      sourceBytes,
      targetWidth: maxDimension,
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final w = image.width.toDouble();
    final h = image.height.toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

    final paint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.high
      ..colorFilter = buildColorFilter(config);
    canvas.drawImage(image, Offset.zero, paint);

    if (config.vignette > 0.01) {
      final center = Offset(w / 2, h / 2);
      final radius = (w > h ? w : h) * 0.78;
      final vigPaint = Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [
            const Color(0x00000000),
            Color.fromRGBO(12, 8, 6, config.vignette.clamp(0.0, 0.5)),
          ],
          const [0.45, 1.0],
        );
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), vigPaint);
    }

    final picture = recorder.endRecording();
    final outImage = await picture.toImage(image.width, image.height);
    final byteData =
        await outImage.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    outImage.dispose();
    codec.dispose();

    if (byteData == null) return sourceBytes;
    return byteData.buffer.asUint8List();
  }

  /// Уменьшить референс-фото так, чтобы и ширина, и высота были `<= maxDimension`
  /// (обязательное требование Cloudflare Workers AI FLUX.2 Klein 4B: <= 512x512).
  static Future<({Uint8List bytes, String mimeType})> resizeForReferenceImage(
    Uint8List sourceBytes, {
    String fallbackMimeType = 'image/jpeg',
    int maxDimension = 512,
  }) async {
    try {
      final codec = await ui.instantiateImageCodec(sourceBytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final origW = image.width;
      final origH = image.height;

      if (origW <= maxDimension && origH <= maxDimension) {
        image.dispose();
        codec.dispose();
        return (bytes: sourceBytes, mimeType: fallbackMimeType);
      }

      final scale = maxDimension / (origW > origH ? origW : origH);
      final targetW = (origW * scale).round().clamp(1, maxDimension);
      final targetH = (origH * scale).round().clamp(1, maxDimension);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
      );
      final paint = Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.high;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, origW.toDouble(), origH.toDouble()),
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
        paint,
      );

      final picture = recorder.endRecording();
      final outImage = await picture.toImage(targetW, targetH);
      final byteData =
          await outImage.toByteData(format: ui.ImageByteFormat.png);

      image.dispose();
      outImage.dispose();
      codec.dispose();

      if (byteData == null) {
        return (bytes: sourceBytes, mimeType: fallbackMimeType);
      }
      return (bytes: byteData.buffer.asUint8List(), mimeType: 'image/png');
    } catch (_) {
      return (bytes: sourceBytes, mimeType: fallbackMimeType);
    }
  }
}
