import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/nutrition_info.dart';

/// Запись во встроенном справочнике КБЖУ продуктов
class NutritionDbEntry {
  final String canonicalName;
  final String category;
  final List<String> aliases;
  final NutritionInfo per100g;
  final double densityGPerMl;
  final double? averagePieceGrams;
  final double? tablespoonGrams;
  final double? teaspoonGrams;

  const NutritionDbEntry({
    required this.canonicalName,
    required this.category,
    required this.aliases,
    required this.per100g,
    this.densityGPerMl = 1.0,
    this.averagePieceGrams,
    this.tablespoonGrams,
    this.teaspoonGrams,
  });

  factory NutritionDbEntry.fromCompactJson(Map<String, dynamic> json) {
    return NutritionDbEntry(
      canonicalName: json['n']?.toString() ?? '',
      category: json['c']?.toString() ?? 'Другое',
      aliases: (json['a'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      per100g: NutritionInfo(
        calories: (json['k'] as num?)?.toDouble() ?? 0,
        protein: (json['p'] as num?)?.toDouble() ?? 0,
        fat: (json['f'] as num?)?.toDouble() ?? 0,
        carbs: (json['cb'] as num?)?.toDouble() ?? 0,
      ),
      densityGPerMl: (json['d'] as num?)?.toDouble() ?? 1.0,
      averagePieceGrams: (json['pg'] as num?)?.toDouble(),
      tablespoonGrams: (json['tb'] as num?)?.toDouble(),
      teaspoonGrams: (json['ts'] as num?)?.toDouble(),
    );
  }
}

/// Встроенный офлайн-справочник из 160+ продуктов (RU / EN)
abstract final class NutritionDatabase {
  static const List<NutritionDbEntry> entries = [
    // ==================== МЯСО И ПТИЦА (22) ====================
    NutritionDbEntry(
      canonicalName: 'Говядина вырезка',
      category: 'Мясо и птица',
      aliases: ['говядина', 'вырезка говяжья', 'говяжья вырезка', 'beef', 'beef tenderloin', 'стейк', 'рибай'],
      per100g: NutritionInfo(calories: 187, protein: 21.3, fat: 11.2, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Говядина лопатка',
      category: 'Мясо и птица',
      aliases: ['говядина мякоть', 'говяжья лопатка', 'beef chuck', 'говядина для тушения'],
      per100g: NutritionInfo(calories: 158, protein: 20.2, fat: 8.5, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Фарш говяжий',
      category: 'Мясо и птица',
      aliases: ['говяжий фарш', 'фарш мясной', 'ground beef', 'minced beef'],
      per100g: NutritionInfo(calories: 254, protein: 17.2, fat: 20.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Телятина',
      category: 'Мясо и птица',
      aliases: ['телячья вырезка', 'veal'],
      per100g: NutritionInfo(calories: 131, protein: 20.5, fat: 5.2, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Свинина корейка',
      category: 'Мясо и птица',
      aliases: ['свинина', 'свиная корейка', 'свиная вырезка', 'pork', 'pork loin'],
      per100g: NutritionInfo(calories: 242, protein: 19.4, fat: 18.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Свинина шея',
      category: 'Мясо и птица',
      aliases: ['свиная шея', 'шейка свиная', 'pork neck', 'pork shoulder'],
      per100g: NutritionInfo(calories: 297, protein: 16.0, fat: 25.8, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Фарш свиной',
      category: 'Мясо и птица',
      aliases: ['свиной фарш', 'ground pork', 'фарш домашний'],
      per100g: NutritionInfo(calories: 263, protein: 16.9, fat: 21.2, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Бекон',
      category: 'Мясо и птица',
      aliases: ['бекон копчёный', 'грудинка', 'bacon', 'панчетта', 'pancetta'],
      per100g: NutritionInfo(calories: 417, protein: 13.7, fat: 40.0, carbs: 0.7),
      averagePieceGrams: 25,
    ),
    NutritionDbEntry(
      canonicalName: 'Сало свиное',
      category: 'Мясо и птица',
      aliases: ['сало', 'шпик', 'lard', 'pork fat'],
      per100g: NutritionInfo(calories: 797, protein: 2.4, fat: 89.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Ветчина',
      category: 'Мясо и птица',
      aliases: ['ветчина варёная', 'прошутто', 'ham', 'prosciutto'],
      per100g: NutritionInfo(calories: 145, protein: 20.9, fat: 6.0, carbs: 1.5),
    ),
    NutritionDbEntry(
      canonicalName: 'Куриная грудка',
      category: 'Мясо и птица',
      aliases: ['куриное филе', 'филе куриное', 'филе курицы', 'курица', 'chicken breast', 'chicken'],
      per100g: NutritionInfo(calories: 113, protein: 23.6, fat: 1.9, carbs: 0.4),
      averagePieceGrams: 220,
    ),
    NutritionDbEntry(
      canonicalName: 'Куриное бедро',
      category: 'Мясо и птица',
      aliases: ['бёдра куриные', 'филе бедра куриного', 'куриные окорочка', 'chicken thigh'],
      per100g: NutritionInfo(calories: 185, protein: 18.7, fat: 12.1, carbs: 0),
      averagePieceGrams: 160,
    ),
    NutritionDbEntry(
      canonicalName: 'Куриные крылья',
      category: 'Мясо и птица',
      aliases: ['крылья куриные', 'крылышки', 'chicken wings'],
      per100g: NutritionInfo(calories: 186, protein: 19.2, fat: 12.2, carbs: 0),
      averagePieceGrams: 90,
    ),
    NutritionDbEntry(
      canonicalName: 'Индейка филе',
      category: 'Мясо и птица',
      aliases: ['индейка', 'грудка индейки', 'филе индейки', 'turkey', 'turkey breast'],
      per100g: NutritionInfo(calories: 115, protein: 23.5, fat: 2.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Утиная грудка',
      category: 'Мясо и птица',
      aliases: ['утка', 'филе утки', 'duck', 'duck breast'],
      per100g: NutritionInfo(calories: 205, protein: 19.0, fat: 14.2, carbs: 0),
      averagePieceGrams: 240,
    ),
    NutritionDbEntry(
      canonicalName: 'Баранина',
      category: 'Мясо и птица',
      aliases: ['баранья корейка', 'баранья нога', 'lamb', 'mutton'],
      per100g: NutritionInfo(calories: 209, protein: 16.5, fat: 16.3, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Печень куриная',
      category: 'Мясо и птица',
      aliases: ['куриная печень', 'chicken liver'],
      per100g: NutritionInfo(calories: 137, protein: 20.4, fat: 5.9, carbs: 0.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Печень говяжья',
      category: 'Мясо и птица',
      aliases: ['говяжья печень', 'печень', 'beef liver'],
      per100g: NutritionInfo(calories: 127, protein: 20.0, fat: 3.7, carbs: 4.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Кролик',
      category: 'Мясо и птица',
      aliases: ['крольчатина', 'rabbit'],
      per100g: NutritionInfo(calories: 156, protein: 21.1, fat: 8.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Колбаса варёная',
      category: 'Мясо и птица',
      aliases: ['докторская колбаса', 'сосиски', 'sausage'],
      per100g: NutritionInfo(calories: 257, protein: 12.8, fat: 22.2, carbs: 1.5),
    ),

    // ==================== РЫБА И МОРЕПРОДУКТЫ (18) ====================
    NutritionDbEntry(
      canonicalName: 'Лосось (сёмга)',
      category: 'Рыба и морепродукты',
      aliases: ['лосось', 'семга', 'филе лосося', 'филе семги', 'salmon', 'salmon fillet', 'красная рыба'],
      per100g: NutritionInfo(calories: 208, protein: 20.4, fat: 13.4, carbs: 0),
      averagePieceGrams: 180,
    ),
    NutritionDbEntry(
      canonicalName: 'Форель',
      category: 'Рыба и морепродукты',
      aliases: ['филе форели', 'форель слабосоленая', 'trout'],
      per100g: NutritionInfo(calories: 148, protein: 20.8, fat: 6.6, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Тунец',
      category: 'Рыба и морепродукты',
      aliases: ['филе тунца', 'тунец свежий', 'тунец консервированный', 'tuna'],
      per100g: NutritionInfo(calories: 132, protein: 28.2, fat: 1.3, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Треска',
      category: 'Рыба и морепродукты',
      aliases: ['филе трески', 'cod', 'белая рыба', 'минтай', 'хек'],
      per100g: NutritionInfo(calories: 82, protein: 17.8, fat: 0.7, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Дорадо',
      category: 'Рыба и морепродукты',
      aliases: ['дорада', 'sea bream', 'dorado'],
      per100g: NutritionInfo(calories: 96, protein: 18.0, fat: 3.0, carbs: 0),
      averagePieceGrams: 350,
    ),
    NutritionDbEntry(
      canonicalName: 'Сибас',
      category: 'Рыба и морепродукты',
      aliases: ['филе сибаса', 'sea bass'],
      per100g: NutritionInfo(calories: 99, protein: 18.4, fat: 2.5, carbs: 0),
      averagePieceGrams: 320,
    ),
    NutritionDbEntry(
      canonicalName: 'Скумбрия',
      category: 'Рыба и морепродукты',
      aliases: ['mackerel'],
      per100g: NutritionInfo(calories: 205, protein: 18.6, fat: 13.9, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Сельдь',
      category: 'Рыба и морепродукты',
      aliases: ['селедка', 'herring'],
      per100g: NutritionInfo(calories: 217, protein: 17.7, fat: 16.0, carbs: 0),
    ),
    NutritionDbEntry(
      canonicalName: 'Креветки',
      category: 'Рыба и морепродукты',
      aliases: ['креветки тигровые', 'креветки королевские', 'креветки очищенные', 'shrimp', 'prawns'],
      per100g: NutritionInfo(calories: 95, protein: 20.5, fat: 1.1, carbs: 0.2),
      averagePieceGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Мясо краба',
      category: 'Рыба и морепродукты',
      aliases: ['краб', 'крабовое мясо', 'камчатский краб', 'крабовые палочки', 'crab', 'crab meat'],
      per100g: NutritionInfo(calories: 87, protein: 18.1, fat: 1.1, carbs: 0.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Кальмары',
      category: 'Рыба и морепродукты',
      aliases: ['кальмар', 'тушка кальмара', 'squid', 'calamari'],
      per100g: NutritionInfo(calories: 92, protein: 18.0, fat: 1.4, carbs: 2.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Мидии',
      category: 'Рыба и морепродукты',
      aliases: ['мидии в створках', 'mussels'],
      per100g: NutritionInfo(calories: 86, protein: 11.9, fat: 2.2, carbs: 3.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Гребешок морской',
      category: 'Рыба и морепродукты',
      aliases: ['гребешки', 'морские гребешки', 'scallops'],
      per100g: NutritionInfo(calories: 88, protein: 17.5, fat: 0.8, carbs: 2.4),
      averagePieceGrams: 30,
    ),
    NutritionDbEntry(
      canonicalName: 'Осьминог',
      category: 'Рыба и морепродукты',
      aliases: ['octopus'],
      per100g: NutritionInfo(calories: 82, protein: 14.9, fat: 1.0, carbs: 2.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Икра красная',
      category: 'Рыба и морепродукты',
      aliases: ['икра лососевая', 'икра тобико', 'тобико', 'икра масаго', 'caviar', 'roe'],
      per100g: NutritionInfo(calories: 249, protein: 31.6, fat: 13.8, carbs: 1.0),
      tablespoonGrams: 20,
      teaspoonGrams: 7,
    ),
    NutritionDbEntry(
      canonicalName: 'Анчоусы',
      category: 'Рыба и морепродукты',
      aliases: ['филе анчоусов', 'anchovies'],
      per100g: NutritionInfo(calories: 210, protein: 28.9, fat: 9.7, carbs: 0),
      averagePieceGrams: 5,
    ),

    // ==================== ОВОЩИ, ГРИБЫ И ЗЕЛЕНЬ (42) ====================
    NutritionDbEntry(
      canonicalName: 'Картофель',
      category: 'Овощи и зелень',
      aliases: ['картошка', 'батат', 'potato', 'potatoes'],
      per100g: NutritionInfo(calories: 77, protein: 2.0, fat: 0.4, carbs: 16.3),
      averagePieceGrams: 130,
    ),
    NutritionDbEntry(
      canonicalName: 'Лук репчатый',
      category: 'Овощи и зелень',
      aliases: ['лук', 'луковица', 'onion', 'yellow onion', 'белый лук'],
      per100g: NutritionInfo(calories: 40, protein: 1.1, fat: 0.1, carbs: 9.3),
      averagePieceGrams: 100,
    ),
    NutritionDbEntry(
      canonicalName: 'Лук красный',
      category: 'Овощи и зелень',
      aliases: ['красный лук', 'ялтинский лук', 'red onion'],
      per100g: NutritionInfo(calories: 42, protein: 1.4, fat: 0.2, carbs: 9.1),
      averagePieceGrams: 95,
    ),
    NutritionDbEntry(
      canonicalName: 'Лук-шалот',
      category: 'Овощи и зелень',
      aliases: ['шалот', 'shallot', 'shallots'],
      per100g: NutritionInfo(calories: 72, protein: 2.5, fat: 0.1, carbs: 16.8),
      averagePieceGrams: 35,
    ),
    NutritionDbEntry(
      canonicalName: 'Лук зелёный',
      category: 'Овощи и зелень',
      aliases: ['зеленый лук', 'лук-порей', 'порей', 'green onion', 'scallion', 'chives', 'leek'],
      per100g: NutritionInfo(calories: 32, protein: 1.8, fat: 0.2, carbs: 7.3),
      averagePieceGrams: 20,
    ),
    NutritionDbEntry(
      canonicalName: 'Чеснок',
      category: 'Овощи и зелень',
      aliases: ['чеснок свежий', 'garlic', 'garlic clove', 'зубчик чеснока'],
      per100g: NutritionInfo(calories: 149, protein: 6.4, fat: 0.5, carbs: 33.1),
      averagePieceGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Морковь',
      category: 'Овощи и зелень',
      aliases: ['морковка', 'carrot', 'carrots'],
      per100g: NutritionInfo(calories: 41, protein: 0.9, fat: 0.2, carbs: 9.6),
      averagePieceGrams: 100,
    ),
    NutritionDbEntry(
      canonicalName: 'Томаты (помидоры)',
      category: 'Овощи и зелень',
      aliases: ['томаты', 'помидоры', 'помидор', 'томат', 'tomato', 'tomatoes'],
      per100g: NutritionInfo(calories: 18, protein: 0.9, fat: 0.2, carbs: 3.9),
      averagePieceGrams: 120,
    ),
    NutritionDbEntry(
      canonicalName: 'Томаты черри',
      category: 'Овощи и зелень',
      aliases: ['черри', 'помидоры черри', 'cherry tomatoes'],
      per100g: NutritionInfo(calories: 20, protein: 0.9, fat: 0.2, carbs: 4.2),
      averagePieceGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Огурцы',
      category: 'Овощи и зелень',
      aliases: ['огурец', 'огурцы свежие', 'cucumber'],
      per100g: NutritionInfo(calories: 15, protein: 0.7, fat: 0.1, carbs: 3.6),
      averagePieceGrams: 110,
    ),
    NutritionDbEntry(
      canonicalName: 'Огурцы маринованные',
      category: 'Овощи и зелень',
      aliases: ['корнишоны', 'соленые огурцы', 'pickles', 'gherkins'],
      per100g: NutritionInfo(calories: 16, protein: 0.6, fat: 0.2, carbs: 2.8),
      averagePieceGrams: 35,
    ),
    NutritionDbEntry(
      canonicalName: 'Каперсы',
      category: 'Овощи и зелень',
      aliases: ['каперсы маринованные', 'capers'],
      per100g: NutritionInfo(calories: 23, protein: 2.4, fat: 0.9, carbs: 4.9),
      tablespoonGrams: 12,
      teaspoonGrams: 4,
    ),
    NutritionDbEntry(
      canonicalName: 'Перец болгарский',
      category: 'Овощи и зелень',
      aliases: ['сладкий перец', 'перец сладкий', 'bell pepper', 'red pepper'],
      per100g: NutritionInfo(calories: 27, protein: 1.0, fat: 0.3, carbs: 6.0),
      averagePieceGrams: 150,
    ),
    NutritionDbEntry(
      canonicalName: 'Перец чили',
      category: 'Овощи и зелень',
      aliases: ['чили', 'острый перец', 'халапеньо', 'chili', 'chili pepper', 'jalapeno'],
      per100g: NutritionInfo(calories: 40, protein: 1.9, fat: 0.4, carbs: 8.8),
      averagePieceGrams: 15,
    ),
    NutritionDbEntry(
      canonicalName: 'Баклажан',
      category: 'Овощи и зелень',
      aliases: ['баклажаны', 'eggplant', 'aubergine'],
      per100g: NutritionInfo(calories: 25, protein: 1.0, fat: 0.2, carbs: 5.9),
      averagePieceGrams: 250,
    ),
    NutritionDbEntry(
      canonicalName: 'Кабачок (цукини)',
      category: 'Овощи и зелень',
      aliases: ['кабачок', 'кабачки', 'цукини', 'цуккини', 'zucchini', 'courgette'],
      per100g: NutritionInfo(calories: 24, protein: 0.6, fat: 0.3, carbs: 4.6),
      averagePieceGrams: 240,
    ),
    NutritionDbEntry(
      canonicalName: 'Капуста белокочанная',
      category: 'Овощи и зелень',
      aliases: ['капуста', 'пекинская капуста', 'cabbage'],
      per100g: NutritionInfo(calories: 25, protein: 1.3, fat: 0.1, carbs: 5.8),
    ),
    NutritionDbEntry(
      canonicalName: 'Цветная капуста',
      category: 'Овощи и зелень',
      aliases: ['капуста цветная', 'cauliflower'],
      per100g: NutritionInfo(calories: 25, protein: 1.9, fat: 0.3, carbs: 5.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Брокколи',
      category: 'Овощи и зелень',
      aliases: ['broccoli'],
      per100g: NutritionInfo(calories: 34, protein: 2.8, fat: 0.4, carbs: 6.6),
    ),
    NutritionDbEntry(
      canonicalName: 'Шпинат',
      category: 'Овощи и зелень',
      aliases: ['шпинат свежий', 'spinach'],
      per100g: NutritionInfo(calories: 23, protein: 2.9, fat: 0.4, carbs: 3.6),
    ),
    NutritionDbEntry(
      canonicalName: 'Руккола',
      category: 'Овощи и зелень',
      aliases: ['рукола', 'arugula', 'rocket'],
      per100g: NutritionInfo(calories: 25, protein: 2.6, fat: 0.7, carbs: 3.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Салат айсберг / романо',
      category: 'Овощи и зелень',
      aliases: ['салат', 'айсберг', 'романо', 'микс салата', 'lettuce', 'romaine'],
      per100g: NutritionInfo(calories: 15, protein: 1.2, fat: 0.2, carbs: 2.9),
    ),
    NutritionDbEntry(
      canonicalName: 'Сельдерей',
      category: 'Овощи и зелень',
      aliases: ['стебель сельдерея', 'celery'],
      per100g: NutritionInfo(calories: 16, protein: 0.7, fat: 0.2, carbs: 3.0),
      averagePieceGrams: 40,
    ),
    NutritionDbEntry(
      canonicalName: 'Свёкла',
      category: 'Овощи и зелень',
      aliases: ['свекла', 'beet', 'beetroot'],
      per100g: NutritionInfo(calories: 43, protein: 1.6, fat: 0.2, carbs: 9.6),
      averagePieceGrams: 180,
    ),
    NutritionDbEntry(
      canonicalName: 'Тыква',
      category: 'Овощи и зелень',
      aliases: ['pumpkin', 'butternut squash'],
      per100g: NutritionInfo(calories: 26, protein: 1.0, fat: 0.1, carbs: 6.5),
    ),
    NutritionDbEntry(
      canonicalName: 'Авокадо',
      category: 'Овощи и зелень',
      aliases: ['avocado'],
      per100g: NutritionInfo(calories: 160, protein: 2.0, fat: 14.7, carbs: 8.5),
      averagePieceGrams: 170,
    ),
    NutritionDbEntry(
      canonicalName: 'Кукуруза',
      category: 'Овощи и зелень',
      aliases: ['кукуруза консервированная', 'corn', 'sweet corn'],
      per100g: NutritionInfo(calories: 86, protein: 3.3, fat: 1.4, carbs: 19.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Горошек зелёный',
      category: 'Овощи и зелень',
      aliases: ['зеленый горошек', 'горошек', 'peas', 'green peas'],
      per100g: NutritionInfo(calories: 81, protein: 5.4, fat: 0.4, carbs: 14.5),
    ),
    NutritionDbEntry(
      canonicalName: 'Фасоль стручковая',
      category: 'Овощи и зелень',
      aliases: ['стручковая фасоль', 'green beans', 'эдамаме'],
      per100g: NutritionInfo(calories: 31, protein: 1.8, fat: 0.2, carbs: 7.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Спаржа',
      category: 'Овощи и зелень',
      aliases: ['спаржа зеленая', 'asparagus'],
      per100g: NutritionInfo(calories: 20, protein: 2.2, fat: 0.1, carbs: 3.9),
      averagePieceGrams: 20,
    ),
    NutritionDbEntry(
      canonicalName: 'Шампиньоны',
      category: 'Овощи и зелень',
      aliases: ['грибы', 'грибы шампиньоны', 'mushrooms', 'button mushrooms', 'шиитаке'],
      per100g: NutritionInfo(calories: 22, protein: 3.1, fat: 0.3, carbs: 3.3),
      averagePieceGrams: 25,
    ),
    NutritionDbEntry(
      canonicalName: 'Вешенки / Белые грибы',
      category: 'Овощи и зелень',
      aliases: ['вешенки', 'белые грибы', 'лисички', 'oyster mushrooms', 'porcini'],
      per100g: NutritionInfo(calories: 33, protein: 3.3, fat: 0.4, carbs: 6.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Укроп',
      category: 'Овощи и зелень',
      aliases: ['укроп свежий', 'dill'],
      per100g: NutritionInfo(calories: 43, protein: 3.5, fat: 1.1, carbs: 7.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Петрушка',
      category: 'Овощи и зелень',
      aliases: ['петрушка свежая', 'parsley'],
      per100g: NutritionInfo(calories: 36, protein: 3.0, fat: 0.8, carbs: 6.3),
    ),
    NutritionDbEntry(
      canonicalName: 'Кинза',
      category: 'Овощи и зелень',
      aliases: ['кинза свежая', 'кориандр свежий', 'cilantro', 'fresh coriander'],
      per100g: NutritionInfo(calories: 23, protein: 2.1, fat: 0.5, carbs: 3.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Базилик',
      category: 'Овощи и зелень',
      aliases: ['базилик свежий', 'basil'],
      per100g: NutritionInfo(calories: 23, protein: 3.2, fat: 0.6, carbs: 2.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Мята',
      category: 'Овощи и зелень',
      aliases: ['мята свежая', 'mint'],
      per100g: NutritionInfo(calories: 44, protein: 3.3, fat: 0.7, carbs: 8.4),
    ),
    NutritionDbEntry(
      canonicalName: 'Розмарин / Тимьян',
      category: 'Овощи и зелень',
      aliases: ['розмарин', 'тимьян', 'чабрец', 'rosemary', 'thyme'],
      per100g: NutritionInfo(calories: 101, protein: 5.6, fat: 1.7, carbs: 24.5),
      averagePieceGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Имбирь свежий',
      category: 'Овощи и зелень',
      aliases: ['имбирь', 'корень имбиря', 'галангал', 'ginger', 'galangal'],
      per100g: NutritionInfo(calories: 80, protein: 1.8, fat: 0.8, carbs: 17.8),
    ),
    NutritionDbEntry(
      canonicalName: 'Лемонграсс',
      category: 'Овощи и зелень',
      aliases: ['лимонное сорго', 'lemongrass', 'листья каффир-лайма', 'каффир лайм'],
      per100g: NutritionInfo(calories: 99, protein: 1.8, fat: 0.5, carbs: 25.3),
      averagePieceGrams: 25,
    ),
    NutritionDbEntry(
      canonicalName: 'Оливки / Маслины',
      category: 'Овощи и зелень',
      aliases: ['оливки', 'маслины', 'olives'],
      per100g: NutritionInfo(calories: 115, protein: 0.8, fat: 10.7, carbs: 6.3),
      averagePieceGrams: 4,
    ),

    // ==================== ФРУКТЫ И ЯГОДЫ (16) ====================
    NutritionDbEntry(
      canonicalName: 'Лимон',
      category: 'Фрукты и ягоды',
      aliases: ['сок лимона', 'лимонный сок', 'цедра лимона', 'lemon', 'lemon juice'],
      per100g: NutritionInfo(calories: 29, protein: 1.1, fat: 0.3, carbs: 9.3),
      averagePieceGrams: 110,
    ),
    NutritionDbEntry(
      canonicalName: 'Лайм',
      category: 'Фрукты и ягоды',
      aliases: ['сок лайма', 'лаймовый сок', 'lime', 'lime juice'],
      per100g: NutritionInfo(calories: 30, protein: 0.7, fat: 0.2, carbs: 10.5),
      averagePieceGrams: 70,
    ),
    NutritionDbEntry(
      canonicalName: 'Апельсин',
      category: 'Фрукты и ягоды',
      aliases: ['апельсиновый сок', 'цедра апельсина', 'orange', 'orange juice'],
      per100g: NutritionInfo(calories: 47, protein: 0.9, fat: 0.1, carbs: 11.8),
      averagePieceGrams: 180,
    ),
    NutritionDbEntry(
      canonicalName: 'Яблоко',
      category: 'Фрукты и ягоды',
      aliases: ['яблоки', 'apple', 'apples'],
      per100g: NutritionInfo(calories: 52, protein: 0.3, fat: 0.2, carbs: 13.8),
      averagePieceGrams: 160,
    ),
    NutritionDbEntry(
      canonicalName: 'Груша',
      category: 'Фрукты и ягоды',
      aliases: ['груши', 'pear'],
      per100g: NutritionInfo(calories: 57, protein: 0.4, fat: 0.1, carbs: 15.2),
      averagePieceGrams: 170,
    ),
    NutritionDbEntry(
      canonicalName: 'Банан',
      category: 'Фрукты и ягоды',
      aliases: ['бананы', 'banana'],
      per100g: NutritionInfo(calories: 89, protein: 1.1, fat: 0.3, carbs: 22.8),
      averagePieceGrams: 120,
    ),
    NutritionDbEntry(
      canonicalName: 'Манго',
      category: 'Фрукты и ягоды',
      aliases: ['mango'],
      per100g: NutritionInfo(calories: 60, protein: 0.8, fat: 0.4, carbs: 15.0),
      averagePieceGrams: 280,
    ),
    NutritionDbEntry(
      canonicalName: 'Ананас',
      category: 'Фрукты и ягоды',
      aliases: ['pineapple'],
      per100g: NutritionInfo(calories: 50, protein: 0.5, fat: 0.1, carbs: 13.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Клубника',
      category: 'Фрукты и ягоды',
      aliases: ['strawberries', 'strawberry'],
      per100g: NutritionInfo(calories: 32, protein: 0.7, fat: 0.3, carbs: 7.7),
      averagePieceGrams: 15,
    ),
    NutritionDbEntry(
      canonicalName: 'Малина',
      category: 'Фрукты и ягоды',
      aliases: ['raspberries', 'raspberry'],
      per100g: NutritionInfo(calories: 52, protein: 1.2, fat: 0.7, carbs: 11.9),
    ),
    NutritionDbEntry(
      canonicalName: 'Черника / Голубика',
      category: 'Фрукты и ягоды',
      aliases: ['черника', 'голубика', 'blueberries', 'blueberry'],
      per100g: NutritionInfo(calories: 57, protein: 0.7, fat: 0.3, carbs: 14.5),
    ),
    NutritionDbEntry(
      canonicalName: 'Вишня',
      category: 'Фрукты и ягоды',
      aliases: ['черешня', 'cherry', 'cherries'],
      per100g: NutritionInfo(calories: 50, protein: 1.0, fat: 0.3, carbs: 12.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Виноград',
      category: 'Фрукты и ягоды',
      aliases: ['grapes'],
      per100g: NutritionInfo(calories: 69, protein: 0.7, fat: 0.2, carbs: 18.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Изюм',
      category: 'Фрукты и ягоды',
      aliases: ['raisins'],
      per100g: NutritionInfo(calories: 299, protein: 3.1, fat: 0.5, carbs: 79.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Чернослив / Курага',
      category: 'Фрукты и ягоды',
      aliases: ['чернослив', 'курага', 'prunes', 'dried apricots'],
      per100g: NutritionInfo(calories: 240, protein: 2.2, fat: 0.4, carbs: 63.9),
    ),

    // ==================== МОЛОЧНОЕ И ЯЙЦА (21) ====================
    NutritionDbEntry(
      canonicalName: 'Яйцо куриное',
      category: 'Молочное и яйца',
      aliases: ['яйцо', 'яйца', 'куриные яйца', 'egg', 'eggs'],
      per100g: NutritionInfo(calories: 155, protein: 12.6, fat: 11.0, carbs: 1.1),
      averagePieceGrams: 55,
    ),
    NutritionDbEntry(
      canonicalName: 'Яичный желток',
      category: 'Молочное и яйца',
      aliases: ['желток', 'желтки', 'яичные желтки', 'egg yolk', 'yolk'],
      per100g: NutritionInfo(calories: 322, protein: 15.9, fat: 26.5, carbs: 3.6),
      averagePieceGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Яичный белок',
      category: 'Молочное и яйца',
      aliases: ['белок яичный', 'белки', 'egg white'],
      per100g: NutritionInfo(calories: 52, protein: 10.9, fat: 0.2, carbs: 0.7),
      averagePieceGrams: 35,
    ),
    NutritionDbEntry(
      canonicalName: 'Молоко 3.2%',
      category: 'Молочное и яйца',
      aliases: ['молоко', 'milk', 'whole milk'],
      per100g: NutritionInfo(calories: 60, protein: 3.0, fat: 3.2, carbs: 4.7),
      densityGPerMl: 1.03,
    ),
    NutritionDbEntry(
      canonicalName: 'Сливки 33%',
      category: 'Молочное и яйца',
      aliases: ['сливки 33', 'сливки 35%', 'сливки жирные', 'сливки для взбивания', 'heavy cream', 'whipping cream'],
      per100g: NutritionInfo(calories: 322, protein: 2.2, fat: 33.0, carbs: 3.2),
      densityGPerMl: 1.0,
    ),
    NutritionDbEntry(
      canonicalName: 'Сливки 20%',
      category: 'Молочное и яйца',
      aliases: ['сливки', 'сливки 20', 'сливки 22%', 'cream', 'double cream'],
      per100g: NutritionInfo(calories: 205, protein: 2.8, fat: 20.0, carbs: 3.7),
      densityGPerMl: 1.01,
    ),
    NutritionDbEntry(
      canonicalName: 'Сливки 10%',
      category: 'Молочное и яйца',
      aliases: ['сливки 10', 'half and half'],
      per100g: NutritionInfo(calories: 118, protein: 2.7, fat: 10.0, carbs: 4.5),
      densityGPerMl: 1.02,
    ),
    NutritionDbEntry(
      canonicalName: 'Сливочное масло',
      category: 'Молочное и яйца',
      aliases: ['масло сливочное', 'масло 82.5%', 'butter', 'unsalted butter'],
      per100g: NutritionInfo(calories: 748, protein: 0.5, fat: 82.5, carbs: 0.8),
      densityGPerMl: 0.91,
      tablespoonGrams: 14,
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Сметана 20%',
      category: 'Молочное и яйца',
      aliases: ['сметана', 'sour cream', 'крем-фреш'],
      per100g: NutritionInfo(calories: 206, protein: 2.8, fat: 20.0, carbs: 3.2),
      tablespoonGrams: 20,
      teaspoonGrams: 7,
    ),
    NutritionDbEntry(
      canonicalName: 'Творог 5%',
      category: 'Молочное и яйца',
      aliases: ['творог', 'творог 9%', 'cottage cheese', 'quark'],
      per100g: NutritionInfo(calories: 121, protein: 17.2, fat: 5.0, carbs: 1.8),
    ),
    NutritionDbEntry(
      canonicalName: 'Сливочный сыр (крем-чиз)',
      category: 'Молочное и яйца',
      aliases: ['сливочный сыр', 'крем-чиз', 'крем чиз', 'творожный сыр', 'филадельфия', 'cream cheese', 'philadelphia'],
      per100g: NutritionInfo(calories: 342, protein: 5.9, fat: 34.2, carbs: 4.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Маскарпоне',
      category: 'Молочное и яйца',
      aliases: ['сыр маскарпоне', 'mascarpone'],
      per100g: NutritionInfo(calories: 412, protein: 4.8, fat: 41.5, carbs: 4.8),
    ),
    NutritionDbEntry(
      canonicalName: 'Рикотта',
      category: 'Молочное и яйца',
      aliases: ['сыр рикотта', 'ricotta'],
      per100g: NutritionInfo(calories: 174, protein: 11.3, fat: 13.0, carbs: 3.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Пармезан',
      category: 'Молочное и яйца',
      aliases: ['сыр пармезан', 'грана падано', 'parmesan', 'parmigiano'],
      per100g: NutritionInfo(calories: 392, protein: 35.8, fat: 25.8, carbs: 3.2),
      tablespoonGrams: 8,
    ),
    NutritionDbEntry(
      canonicalName: 'Моцарелла',
      category: 'Молочное и яйца',
      aliases: ['сыр моцарелла', 'страчателла', 'буррата', 'mozzarella'],
      per100g: NutritionInfo(calories: 280, protein: 22.0, fat: 21.0, carbs: 2.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Чеддер / Твёрдый сыр',
      category: 'Молочное и яйца',
      aliases: ['сыр', 'сыр твердый', 'чеддер', 'гауда', 'эдам', 'сыр российский', 'cheddar', 'cheese'],
      per100g: NutritionInfo(calories: 403, protein: 24.9, fat: 33.1, carbs: 1.3),
    ),
    NutritionDbEntry(
      canonicalName: 'Фета / Брынза',
      category: 'Молочное и яйца',
      aliases: ['фета', 'сыр фета', 'брынза', 'feta'],
      per100g: NutritionInfo(calories: 264, protein: 14.2, fat: 21.3, carbs: 4.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Йогурт греческий',
      category: 'Молочное и яйца',
      aliases: ['йогурт', 'греческий йогурт', 'greek yogurt', 'yogurt'],
      per100g: NutritionInfo(calories: 73, protein: 9.0, fat: 2.0, carbs: 4.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Кефир',
      category: 'Молочное и яйца',
      aliases: ['кефир 2.5%', 'kefir', 'buttermilk'],
      per100g: NutritionInfo(calories: 53, protein: 2.9, fat: 2.5, carbs: 4.0),
      densityGPerMl: 1.03,
    ),
    NutritionDbEntry(
      canonicalName: 'Сгущённое молоко',
      category: 'Молочное и яйца',
      aliases: ['сгущенка', 'молоко сгущенное', 'condensed milk'],
      per100g: NutritionInfo(calories: 321, protein: 7.9, fat: 8.7, carbs: 54.4),
      densityGPerMl: 1.3,
      tablespoonGrams: 20,
    ),

    // ==================== МАСЛА, ЖИРЫ И ОРЕХИ (16) ====================
    NutritionDbEntry(
      canonicalName: 'Оливковое масло',
      category: 'Масла и орехи',
      aliases: ['масло оливковое', 'olive oil', 'extra virgin olive oil'],
      per100g: NutritionInfo(calories: 884, protein: 0, fat: 100.0, carbs: 0),
      densityGPerMl: 0.92,
      tablespoonGrams: 14,
      teaspoonGrams: 4.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Подсолнечное / Растительное масло',
      category: 'Масла и орехи',
      aliases: ['масло растительное', 'растительное масло', 'подсолнечное масло', 'масло подсолнечное', 'vegetable oil', 'sunflower oil', 'canola oil', 'рапсовое масло'],
      per100g: NutritionInfo(calories: 884, protein: 0, fat: 100.0, carbs: 0),
      densityGPerMl: 0.92,
      tablespoonGrams: 14,
      teaspoonGrams: 4.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Кунжутное масло',
      category: 'Масла и орехи',
      aliases: ['масло кунжутное', 'sesame oil'],
      per100g: NutritionInfo(calories: 884, protein: 0, fat: 100.0, carbs: 0),
      densityGPerMl: 0.92,
      tablespoonGrams: 14,
      teaspoonGrams: 4.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Трюфельное масло',
      category: 'Масла и орехи',
      aliases: ['масло трюфельное', 'truffle oil'],
      per100g: NutritionInfo(calories: 884, protein: 0, fat: 100.0, carbs: 0),
      densityGPerMl: 0.92,
      tablespoonGrams: 14,
      teaspoonGrams: 4.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Кокосовое масло',
      category: 'Масла и орехи',
      aliases: ['масло кокосовое', 'coconut oil'],
      per100g: NutritionInfo(calories: 862, protein: 0, fat: 100.0, carbs: 0),
      densityGPerMl: 0.92,
      tablespoonGrams: 14,
    ),
    NutritionDbEntry(
      canonicalName: 'Грецкий орех',
      category: 'Масла и орехи',
      aliases: ['грецкие орехи', 'walnuts', 'walnut'],
      per100g: NutritionInfo(calories: 654, protein: 15.2, fat: 65.2, carbs: 13.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Миндаль',
      category: 'Масла и орехи',
      aliases: ['миндальные лепестки', 'almonds', 'almond'],
      per100g: NutritionInfo(calories: 579, protein: 21.2, fat: 49.9, carbs: 21.6),
    ),
    NutritionDbEntry(
      canonicalName: 'Фундук',
      category: 'Масла и орехи',
      aliases: ['лесной орех', 'hazelnuts'],
      per100g: NutritionInfo(calories: 628, protein: 15.0, fat: 60.8, carbs: 16.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Кешью',
      category: 'Масла и орехи',
      aliases: ['cashews', 'cashew'],
      per100g: NutritionInfo(calories: 553, protein: 18.2, fat: 43.9, carbs: 30.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Арахис',
      category: 'Масла и орехи',
      aliases: ['peanuts', 'арахисовая паста', 'peanut butter'],
      per100g: NutritionInfo(calories: 567, protein: 25.8, fat: 49.2, carbs: 16.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Кедровый орех',
      category: 'Масла и орехи',
      aliases: ['кедровые орехи', 'кедровые орешки', 'pine nuts'],
      per100g: NutritionInfo(calories: 673, protein: 13.7, fat: 68.4, carbs: 13.1),
    ),
    NutritionDbEntry(
      canonicalName: 'Фисташки',
      category: 'Масла и орехи',
      aliases: ['pistachios'],
      per100g: NutritionInfo(calories: 562, protein: 20.2, fat: 45.4, carbs: 27.2),
    ),
    NutritionDbEntry(
      canonicalName: 'Кунжут',
      category: 'Масла и орехи',
      aliases: ['кунжут белый', 'кунжут черный', 'семена кунжута', 'sesame', 'sesame seeds'],
      per100g: NutritionInfo(calories: 573, protein: 17.7, fat: 49.7, carbs: 23.4),
      tablespoonGrams: 10,
      teaspoonGrams: 3.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Семена тыквы / подсолнечника',
      category: 'Масла и орехи',
      aliases: ['тыквенные семечки', 'семечки', 'pumpkin seeds', 'sunflower seeds'],
      per100g: NutritionInfo(calories: 559, protein: 30.2, fat: 49.1, carbs: 10.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Семена чиа',
      category: 'Масла и орехи',
      aliases: ['чиа', 'chia seeds'],
      per100g: NutritionInfo(calories: 486, protein: 16.5, fat: 30.7, carbs: 42.1),
    ),

    // ==================== КРУПЫ, МУКА, ПАСТА И ВЫПЕЧКА (26) ====================
    NutritionDbEntry(
      canonicalName: 'Мука пшеничная',
      category: 'Бакалея и выпечка',
      aliases: ['мука', 'пшеничная мука', 'flour', 'all-purpose flour', 'wheat flour'],
      per100g: NutritionInfo(calories: 364, protein: 10.3, fat: 1.0, carbs: 76.3),
      densityGPerMl: 0.62,
      tablespoonGrams: 12,
      teaspoonGrams: 4,
    ),
    NutritionDbEntry(
      canonicalName: 'Мука миндальная',
      category: 'Бакалея и выпечка',
      aliases: ['миндальная мука', 'almond flour'],
      per100g: NutritionInfo(calories: 571, protein: 21.4, fat: 50.0, carbs: 21.4),
      densityGPerMl: 0.45,
    ),
    NutritionDbEntry(
      canonicalName: 'Мука кукурузная / ржаная / рисовая',
      category: 'Бакалея и выпечка',
      aliases: ['ржаная мука', 'кукурузная мука', 'рисовая мука', 'cornmeal', 'rice flour', 'rye flour'],
      per100g: NutritionInfo(calories: 350, protein: 8.5, fat: 1.8, carbs: 75.0),
      densityGPerMl: 0.62,
    ),
    NutritionDbEntry(
      canonicalName: 'Крахмал кукурузный / картофельный',
      category: 'Бакалея и выпечка',
      aliases: ['крахмал', 'кукурузный крахмал', 'картофельный крахмал', 'cornstarch', 'starch'],
      per100g: NutritionInfo(calories: 381, protein: 0.3, fat: 0.1, carbs: 91.3),
      tablespoonGrams: 12,
      teaspoonGrams: 4,
    ),
    NutritionDbEntry(
      canonicalName: 'Рис белый / жасмин / басмати',
      category: 'Бакалея и выпечка',
      aliases: ['рис', 'рис жасмин', 'рис басмати', 'рис арборио', 'рис для суши', 'rice', 'white rice', 'basmati'],
      per100g: NutritionInfo(calories: 358, protein: 7.0, fat: 0.6, carbs: 79.9),
      densityGPerMl: 0.85,
    ),
    NutritionDbEntry(
      canonicalName: 'Гречка',
      category: 'Бакалея и выпечка',
      aliases: ['гречневая крупа', 'buckwheat'],
      per100g: NutritionInfo(calories: 343, protein: 13.3, fat: 3.4, carbs: 71.5),
      densityGPerMl: 0.82,
    ),
    NutritionDbEntry(
      canonicalName: 'Овсяные хлопья',
      category: 'Бакалея и выпечка',
      aliases: ['овсянка', 'геркулес', 'oats', 'oatmeal'],
      per100g: NutritionInfo(calories: 389, protein: 16.9, fat: 6.9, carbs: 66.3),
      densityGPerMl: 0.42,
    ),
    NutritionDbEntry(
      canonicalName: 'Киноа / Булгур / Кускус',
      category: 'Бакалея и выпечка',
      aliases: ['киноа', 'булгур', 'кускус', 'quinoa', 'bulgur', 'couscous'],
      per100g: NutritionInfo(calories: 368, protein: 14.1, fat: 6.1, carbs: 64.2),
      densityGPerMl: 0.75,
    ),
    NutritionDbEntry(
      canonicalName: 'Паста / Макароны (сухие)',
      category: 'Бакалея и выпечка',
      aliases: ['паста', 'спагетти', 'макароны', 'феттуччине', 'пенне', 'лапша', 'удон', 'pasta', 'spaghetti', 'noodles'],
      per100g: NutritionInfo(calories: 359, protein: 12.5, fat: 1.5, carbs: 74.7),
    ),
    NutritionDbEntry(
      canonicalName: 'Нут / Чечевица / Фасоль (сухие)',
      category: 'Бакалея и выпечка',
      aliases: ['нут', 'чечевица', 'фасоль', 'chickpeas', 'lentils', 'beans'],
      per100g: NutritionInfo(calories: 353, protein: 22.0, fat: 4.0, carbs: 60.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Хлеб / Багет / Бриошь',
      category: 'Бакалея и выпечка',
      aliases: ['хлеб', 'багет', 'бриошь', 'чиабатта', 'тост', 'bread', 'baguette', 'brioche'],
      per100g: NutritionInfo(calories: 265, protein: 9.0, fat: 3.2, carbs: 49.0),
      averagePieceGrams: 35,
    ),
    NutritionDbEntry(
      canonicalName: 'Панировочные сухари / Панко',
      category: 'Бакалея и выпечка',
      aliases: ['сухари', 'панировочные сухари', 'панко', 'breadcrumbs', 'panko'],
      per100g: NutritionInfo(calories: 395, protein: 13.4, fat: 5.3, carbs: 72.0),
      tablespoonGrams: 10,
    ),
    NutritionDbEntry(
      canonicalName: 'Слоёное тесто',
      category: 'Бакалея и выпечка',
      aliases: ['тесто слоеное', 'puff pastry'],
      per100g: NutritionInfo(calories: 400, protein: 6.0, fat: 25.0, carbs: 38.0),
    ),
    NutritionDbEntry(
      canonicalName: 'Сахар',
      category: 'Бакалея и выпечка',
      aliases: ['сахар белый', 'сахар коричневый', 'тростниковый сахар', 'сахарная пудра', 'sugar', 'brown sugar', 'powdered sugar'],
      per100g: NutritionInfo(calories: 387, protein: 0, fat: 0, carbs: 99.8),
      densityGPerMl: 0.85,
      tablespoonGrams: 15,
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Мёд',
      category: 'Бакалея и выпечка',
      aliases: ['мед', 'honey'],
      per100g: NutritionInfo(calories: 304, protein: 0.3, fat: 0, carbs: 82.4),
      densityGPerMl: 1.42,
      tablespoonGrams: 21,
      teaspoonGrams: 7,
    ),
    NutritionDbEntry(
      canonicalName: 'Кленовый сироп',
      category: 'Бакалея и выпечка',
      aliases: ['сироп кленовый', 'maple syrup', 'сироп'],
      per100g: NutritionInfo(calories: 260, protein: 0, fat: 0.1, carbs: 67.0),
      densityGPerMl: 1.32,
      tablespoonGrams: 20,
    ),
    NutritionDbEntry(
      canonicalName: 'Какао-порошок',
      category: 'Бакалея и выпечка',
      aliases: ['какао', 'какао порошок', 'cocoa', 'cocoa powder'],
      per100g: NutritionInfo(calories: 228, protein: 19.6, fat: 13.7, carbs: 57.9),
      tablespoonGrams: 8,
      teaspoonGrams: 3,
    ),
    NutritionDbEntry(
      canonicalName: 'Тёмный шоколад 70%',
      category: 'Бакалея и выпечка',
      aliases: ['темный шоколад', 'горький шоколад', 'шоколад', 'dark chocolate', 'chocolate'],
      per100g: NutritionInfo(calories: 598, protein: 7.8, fat: 42.6, carbs: 45.9),
    ),
    NutritionDbEntry(
      canonicalName: 'Молочный / Белый шоколад',
      category: 'Бакалея и выпечка',
      aliases: ['молочный шоколад', 'белый шоколад', 'milk chocolate', 'white chocolate'],
      per100g: NutritionInfo(calories: 535, protein: 7.6, fat: 29.7, carbs: 59.4),
    ),
    NutritionDbEntry(
      canonicalName: 'Желатин',
      category: 'Бакалея и выпечка',
      aliases: ['желатин листовой', 'агар-агар', 'gelatin'],
      per100g: NutritionInfo(calories: 355, protein: 87.2, fat: 0.4, carbs: 0.7),
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Кофе молотый / эспрессо',
      category: 'Бакалея и выпечка',
      aliases: ['кофе', 'эспрессо', 'coffee', 'espresso'],
      per100g: NutritionInfo(calories: 2, protein: 0.1, fat: 0, carbs: 0.3),
      densityGPerMl: 1.0,
    ),

    // ==================== СОУСЫ, БУЛЬОНЫ И АЗИЯ (25) ====================
    NutritionDbEntry(
      canonicalName: 'Вода',
      category: 'Соусы и бульоны',
      aliases: ['вода кипяченая', 'вода теплая', 'кипяток', 'лед', 'water'],
      per100g: NutritionInfo(calories: 0, protein: 0, fat: 0, carbs: 0),
      densityGPerMl: 1.0,
    ),
    NutritionDbEntry(
      canonicalName: 'Бульон куриный / говяжий / овощной',
      category: 'Соусы и бульоны',
      aliases: ['бульон', 'куриный бульон', 'говяжий бульон', 'овощной бульон', 'рыбный бульон', 'broth', 'stock', 'chicken stock'],
      per100g: NutritionInfo(calories: 15, protein: 1.8, fat: 0.5, carbs: 0.8),
      densityGPerMl: 1.0,
    ),
    NutritionDbEntry(
      canonicalName: 'Томатная паста',
      category: 'Соусы и бульоны',
      aliases: ['паста томатная', 'tomato paste'],
      per100g: NutritionInfo(calories: 82, protein: 4.3, fat: 0.5, carbs: 18.9),
      tablespoonGrams: 20,
      teaspoonGrams: 7,
    ),
    NutritionDbEntry(
      canonicalName: 'Томаты протёртые (пассата / пилати)',
      category: 'Соусы и бульоны',
      aliases: ['пассата', 'томаты в собственном соку', 'протертые томаты', 'пилати', 'passata', 'crushed tomatoes'],
      per100g: NutritionInfo(calories: 32, protein: 1.6, fat: 0.3, carbs: 6.5),
      densityGPerMl: 1.05,
    ),
    NutritionDbEntry(
      canonicalName: 'Майонез',
      category: 'Соусы и бульоны',
      aliases: ['майонез японский', 'майонез домашний', 'mayonnaise', 'mayo'],
      per100g: NutritionInfo(calories: 627, protein: 2.8, fat: 67.0, carbs: 2.6),
      tablespoonGrams: 15,
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Горчица дижонская',
      category: 'Соусы и бульоны',
      aliases: ['горчица', 'дижонская горчица', 'зернистая горчица', 'mustard', 'dijon mustard'],
      per100g: NutritionInfo(calories: 66, protein: 4.4, fat: 4.0, carbs: 5.3),
      tablespoonGrams: 15,
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Кетчуп',
      category: 'Соусы и бульоны',
      aliases: ['ketchup'],
      per100g: NutritionInfo(calories: 112, protein: 1.7, fat: 0.1, carbs: 25.8),
      tablespoonGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Уксус (винный / яблочный / рисовый)',
      category: 'Соусы и бульоны',
      aliases: ['уксус', 'яблочный уксус', 'винный уксус', 'рисовый уксус', 'бальзамический уксус', 'уксус 9%', 'vinegar', 'rice vinegar', 'balsamic vinegar'],
      per100g: NutritionInfo(calories: 21, protein: 0, fat: 0, carbs: 0.9),
      densityGPerMl: 1.01,
      tablespoonGrams: 15,
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Вино белое / красное сухое',
      category: 'Соусы и бульоны',
      aliases: ['вино белое', 'белое вино', 'красное вино', 'саке', 'сакэ', 'white wine', 'red wine', 'sake'],
      per100g: NutritionInfo(calories: 82, protein: 0.1, fat: 0, carbs: 2.6),
      densityGPerMl: 0.99,
    ),
    NutritionDbEntry(
      canonicalName: 'Соевый соус',
      category: 'Соусы и бульоны',
      aliases: ['соус соевый', 'soy sauce'],
      per100g: NutritionInfo(calories: 53, protein: 8.1, fat: 0.6, carbs: 4.9),
      densityGPerMl: 1.15,
      tablespoonGrams: 17,
      teaspoonGrams: 5.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Паста мисо',
      category: 'Соусы и бульоны',
      aliases: ['мисо паста', 'мисо', 'широ мисо', 'белая паста мисо', 'miso', 'miso paste'],
      per100g: NutritionInfo(calories: 199, protein: 11.7, fat: 6.0, carbs: 26.5),
      tablespoonGrams: 18,
      teaspoonGrams: 6,
    ),
    NutritionDbEntry(
      canonicalName: 'Мирин',
      category: 'Соусы и бульоны',
      aliases: ['соус мирин', 'mirin'],
      per100g: NutritionInfo(calories: 226, protein: 0.2, fat: 0, carbs: 43.2),
      densityGPerMl: 1.15,
      tablespoonGrams: 17,
    ),
    NutritionDbEntry(
      canonicalName: 'Терияки / Устричный соус',
      category: 'Соусы и бульоны',
      aliases: ['терияки', 'соус терияки', 'устричный соус', 'унаги', 'teriyaki', 'oyster sauce'],
      per100g: NutritionInfo(calories: 89, protein: 5.9, fat: 0, carbs: 15.6),
      densityGPerMl: 1.15,
      tablespoonGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Рыбный соус',
      category: 'Соусы и бульоны',
      aliases: ['соус рыбный', 'fish sauce'],
      per100g: NutritionInfo(calories: 35, protein: 5.1, fat: 0, carbs: 3.6),
      densityGPerMl: 1.15,
      tablespoonGrams: 17,
    ),
    NutritionDbEntry(
      canonicalName: 'Соус Шрирача / Сладкий чили',
      category: 'Соусы и бульоны',
      aliases: ['шрирача', 'сладкий чили', 'табаско', 'sriracha', 'sweet chili', 'tabasco'],
      per100g: NutritionInfo(calories: 93, protein: 2.0, fat: 0.8, carbs: 19.2),
      tablespoonGrams: 17,
      teaspoonGrams: 6,
    ),
    NutritionDbEntry(
      canonicalName: 'Вустерширский соус',
      category: 'Соусы и бульоны',
      aliases: ['ворчестер', 'вустерский соус', 'worcestershire', 'worcestershire sauce'],
      per100g: NutritionInfo(calories: 78, protein: 0, fat: 0, carbs: 19.5),
      tablespoonGrams: 17,
      teaspoonGrams: 5.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Кокосовое молоко',
      category: 'Соусы и бульоны',
      aliases: ['молоко кокосовое', 'кокосовые сливки', 'coconut milk', 'coconut cream'],
      per100g: NutritionInfo(calories: 197, protein: 2.0, fat: 21.3, carbs: 2.8),
      densityGPerMl: 1.0,
    ),
    NutritionDbEntry(
      canonicalName: 'Паста Том Ям / Карри',
      category: 'Соусы и бульоны',
      aliases: ['паста том ям', 'том ям паста', 'карри паста', 'tom yum paste', 'curry paste'],
      per100g: NutritionInfo(calories: 145, protein: 3.5, fat: 7.2, carbs: 16.4),
      tablespoonGrams: 18,
    ),
    NutritionDbEntry(
      canonicalName: 'Тофу',
      category: 'Соусы и бульоны',
      aliases: ['сыр тофу', 'tofu'],
      per100g: NutritionInfo(calories: 76, protein: 8.1, fat: 4.8, carbs: 1.9),
    ),
    NutritionDbEntry(
      canonicalName: 'Тахини (кунжутная паста)',
      category: 'Соусы и бульоны',
      aliases: ['тахини', 'кунжутная паста', 'tahini'],
      per100g: NutritionInfo(calories: 595, protein: 17.0, fat: 53.8, carbs: 21.2),
      tablespoonGrams: 15,
    ),
    NutritionDbEntry(
      canonicalName: 'Нори',
      category: 'Соусы и бульоны',
      aliases: ['листы нори', 'nori'],
      per100g: NutritionInfo(calories: 35, protein: 5.8, fat: 0.3, carbs: 5.1),
      averagePieceGrams: 3,
    ),
    NutritionDbEntry(
      canonicalName: 'Кимчи',
      category: 'Соусы и бульоны',
      aliases: ['kimchi'],
      per100g: NutritionInfo(calories: 15, protein: 1.1, fat: 0.5, carbs: 2.4),
    ),

    // ==================== СПЕЦИИ, СОЛЬ И РАЗРЫХЛИТЕЛИ (13) ====================
    NutritionDbEntry(
      canonicalName: 'Соль',
      category: 'Специи и добавки',
      aliases: ['соль морская', 'соль поваренная', 'мальдон', 'salt', 'sea salt'],
      per100g: NutritionInfo(calories: 0, protein: 0, fat: 0, carbs: 0),
      tablespoonGrams: 20,
      teaspoonGrams: 7,
    ),
    NutritionDbEntry(
      canonicalName: 'Перец чёрный молотый',
      category: 'Специи и добавки',
      aliases: ['перец черный', 'черный перец', 'перец горошком', 'black pepper', 'pepper'],
      per100g: NutritionInfo(calories: 251, protein: 10.4, fat: 3.3, carbs: 63.9),
      teaspoonGrams: 2.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Паприка',
      category: 'Специи и добавки',
      aliases: ['паприка копченая', 'копченая паприка', 'paprika'],
      per100g: NutritionInfo(calories: 282, protein: 14.1, fat: 12.9, carbs: 53.9),
      teaspoonGrams: 2.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Куркума',
      category: 'Специи и добавки',
      aliases: ['turmeric'],
      per100g: NutritionInfo(calories: 312, protein: 9.7, fat: 3.3, carbs: 67.1),
      teaspoonGrams: 3,
    ),
    NutritionDbEntry(
      canonicalName: 'Зира / Кориандр молотый',
      category: 'Специи и добавки',
      aliases: ['зира', 'кумин', 'кориандр', 'cumin', 'coriander'],
      per100g: NutritionInfo(calories: 375, protein: 17.8, fat: 22.3, carbs: 44.2),
      teaspoonGrams: 2.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Корица',
      category: 'Специи и добавки',
      aliases: ['корица молотая', 'cinnamon'],
      per100g: NutritionInfo(calories: 247, protein: 4.0, fat: 1.2, carbs: 80.6),
      teaspoonGrams: 2.6,
    ),
    NutritionDbEntry(
      canonicalName: 'Мускатный орех',
      category: 'Специи и добавки',
      aliases: ['nutmeg'],
      per100g: NutritionInfo(calories: 525, protein: 5.8, fat: 36.3, carbs: 49.3),
      teaspoonGrams: 2.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Ванильный экстракт / Ванильный сахар',
      category: 'Специи и добавки',
      aliases: ['ваниль', 'ванильный экстракт', 'ванилин', 'ванильный сахар', 'vanilla', 'vanilla extract'],
      per100g: NutritionInfo(calories: 288, protein: 0.1, fat: 0.1, carbs: 12.7),
      teaspoonGrams: 4.5,
    ),
    NutritionDbEntry(
      canonicalName: 'Разрыхлитель',
      category: 'Специи и добавки',
      aliases: ['разрыхлитель теста', 'baking powder'],
      per100g: NutritionInfo(calories: 53, protein: 0, fat: 0, carbs: 27.7),
      teaspoonGrams: 4,
    ),
    NutritionDbEntry(
      canonicalName: 'Сода пищевая',
      category: 'Специи и добавки',
      aliases: ['сода', 'пищевая сода', 'baking soda'],
      per100g: NutritionInfo(calories: 0, protein: 0, fat: 0, carbs: 0),
      teaspoonGrams: 5,
    ),
    NutritionDbEntry(
      canonicalName: 'Дрожжи сухие',
      category: 'Специи и добавки',
      aliases: ['дрожжи', 'yeast', 'dry yeast'],
      per100g: NutritionInfo(calories: 325, protein: 40.4, fat: 7.6, carbs: 41.2),
      teaspoonGrams: 3.5,
    ),
  ];

  static List<NutritionDbEntry>? _extraEntries;
  static List<NutritionDbEntry>? _combinedCache;
  static Future<bool>? _loadFuture;

  /// Полный список продуктов: базовые 181 + лениво подгруженные 243+ из assets/data/nutrition_db_extra.json
  static List<NutritionDbEntry> get allEntries {
    final extra = _extraEntries;
    if (extra == null || extra.isEmpty) return entries;
    return _combinedCache ??= List<NutritionDbEntry>.unmodifiable([
      ...entries,
      ...extra,
    ]);
  }

  /// Лениво загружает расширенный справочник продуктов (420+ позиций) без блокировки старта приложения.
  static Future<bool> ensureExtraLoaded() {
    if (_extraEntries != null) return Future<bool>.value(false);
    return _loadFuture ??= _loadExtraInternal();
  }

  static Future<bool> _loadExtraInternal() async {
    try {
      final raw = await rootBundle.loadString('assets/data/nutrition_db_extra.json');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final parsed = decoded
            .whereType<Map>()
            .map((e) => NutritionDbEntry.fromCompactJson(Map<String, dynamic>.from(e)))
            .where((e) => e.canonicalName.isNotEmpty)
            .toList();
        _extraEntries = parsed;
        _combinedCache = null;
        return parsed.isNotEmpty;
      }
    } catch (_) {}
    _extraEntries = const [];
    return false;
  }

  static List<String> get categories {
    final seen = <String>{};
    final result = <String>[];
    for (final e in allEntries) {
      if (seen.add(e.category)) {
        result.add(e.category);
      }
    }
    return result;
  }
}
