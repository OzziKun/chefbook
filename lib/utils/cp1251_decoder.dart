import 'dart:convert';
import 'dart:typed_data';

/// Встроенный декодер Windows-1251 (CP1251) -> UTF-8 (без внешних зависимостей, Android/iOS/Web).
/// Необходим для корректного парсинга российских кулинарных сайтов (povarenok.ru, russianfood.com и др.).
abstract final class Cp1251Decoder {
  static const List<int> _table = <int>[
    // 0x80 - 0x8F
    0x0402, 0x0403, 0x201A, 0x0453, 0x201E, 0x2026, 0x2020, 0x2021,
    0x20AC, 0x2030, 0x0409, 0x2039, 0x040A, 0x040C, 0x040B, 0x040F,
    // 0x90 - 0x9F
    0x0452, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x0098, 0x2122, 0x0459, 0x203A, 0x045A, 0x045C, 0x045B, 0x045F,
    // 0xA0 - 0xAF
    0x00A0, 0x040E, 0x045E, 0x0408, 0x00A4, 0x0490, 0x00A6, 0x00A7,
    0x0401, 0x00A9, 0x0404, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x0407,
    // 0xB0 - 0xBF
    0x00B0, 0x00B1, 0x0406, 0x0456, 0x0491, 0x00B5, 0x00B6, 0x00B7,
    0x0451, 0x2116, 0x0454, 0x00BB, 0x0458, 0x0405, 0x0455, 0x0457,
    // 0xC0 - 0xCF (А-П)
    0x0410, 0x0411, 0x0412, 0x0413, 0x0414, 0x0415, 0x0416, 0x0417,
    0x0418, 0x0419, 0x041A, 0x041B, 0x041C, 0x041D, 0x041E, 0x041F,
    // 0xD0 - 0xDF (Р-Я)
    0x0420, 0x0421, 0x0422, 0x0423, 0x0424, 0x0425, 0x0426, 0x0427,
    0x0428, 0x0429, 0x042A, 0x042B, 0x042C, 0x042D, 0x042E, 0x042F,
    // 0xE0 - 0xEF (а-п)
    0x0430, 0x0431, 0x0432, 0x0433, 0x0434, 0x0435, 0x0436, 0x0437,
    0x0438, 0x0439, 0x043A, 0x043B, 0x043C, 0x043D, 0x043E, 0x043F,
    // 0xF0 - 0xFF (р-я)
    0x0440, 0x0441, 0x0442, 0x0443, 0x0444, 0x0445, 0x0446, 0x0447,
    0x0448, 0x0449, 0x044A, 0x044B, 0x044C, 0x044D, 0x044E, 0x044F,
  ];

  /// Декодировать массив байт Windows-1251 в Dart String
  static String decode(List<int> bytes) {
    final codeUnits = Uint16List(bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i] & 0xFF;
      codeUnits[i] = b < 0x80 ? b : _table[b - 0x80];
    }
    return String.fromCharCodes(codeUnits);
  }

  /// Определить, указана ли кодировка Windows-1251 / CP1251 в заголовке или HTML-метатеге
  static bool isCp1251Declared(List<int> bytes, {String? contentTypeHeader}) {
    final ct = (contentTypeHeader ?? '').toLowerCase();
    if (ct.contains('windows-1251') || ct.contains('cp1251')) {
      return true;
    }
    if (ct.contains('utf-8') || ct.contains('utf8')) {
      return false;
    }

    final headLen = bytes.length < 4096 ? bytes.length : 4096;
    final headAscii = latin1.decode(bytes.sublist(0, headLen), allowInvalid: true).toLowerCase();
    return RegExp(
      r'charset\s*=\s*["\x27]?\s*(windows-1251|cp1251)',
      caseSensitive: false,
    ).hasMatch(headAscii);
  }

  /// Автоматическое декодирование HTTP-ответа HTML с поддержкой UTF-8 и Windows-1251
  static String decodeHtmlBytes(List<int> bytes, {String? contentTypeHeader}) {
    if (bytes.isEmpty) return '';
    if (isCp1251Declared(bytes, contentTypeHeader: contentTypeHeader)) {
      return decode(bytes);
    }
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      // Если UTF-8 невалиден и в потоке много байт 0xC0..0xFF (кириллица CP1251), декодируем как CP1251
      var cyrillicLike = 0;
      for (final b in bytes) {
        if (b >= 0xC0 && b <= 0xFF) cyrillicLike++;
      }
      if (cyrillicLike >= 8) {
        return decode(bytes);
      }
      return utf8.decode(bytes, allowMalformed: true);
    }
  }
}
