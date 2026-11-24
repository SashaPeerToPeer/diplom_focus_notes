// fake_notes_defaults.dart

class FakeNoteSettings {
  final String id;

  /// Пользовательский заголовок (может быть пустым)
  final String title;

  /// Контент строками
  final List<String> list;

  /// Дата отдельно
  final int year;  // 2025
  final int month; // 1..12
  final int day;   // 1..31

  /// Закреплено
  final bool pinned;

  const FakeNoteSettings(
      this.id,
      this.title,
      this.list, {
        required this.year,
        required this.month,
        required this.day,
        this.pinned = false,
      });

  factory FakeNoteSettings.empty(String id, {required int year}) => FakeNoteSettings(
    id,
    '',
    const [],
    year: year,
    month: 1,
    day: 10,
    pinned: false,
  );

  /// iOS-логика отображения:
  /// - если title НЕ пустой → title = title, subtitleText = first(list) or "Нет дополнительного текста"
  /// - если title пустой → title = first(list) or "Без названия"
  ///                    subtitleText = second(list) or "Нет дополнительного текста"
  String get displayTitle {
    final t = title.trim();
    if (t.isNotEmpty) return t;

    final first = list.isNotEmpty ? list.first.trim() : '';
    if (first.isNotEmpty) return first;

    return 'Без названия';
  }

  String get _subtitleText {
    final t = title.trim();
    if (t.isNotEmpty) {
      final first = list.isNotEmpty ? list.first.trim() : '';
      return first.isNotEmpty ? first : 'Нет дополнительного текста';
    } else {
      final second = list.length >= 2 ? list[1].trim() : '';
      return second.isNotEmpty ? second : 'Нет дополнительного текста';
    }
  }

  /// Ключ сортировки по дате (новые — с большим значением).
  int get sortKey => DateTime(year, month, day).millisecondsSinceEpoch;

  String get displayDateToken {
    final dd = day.toString().padLeft(2, '0');
    final mm = month.toString().padLeft(2, '0');
    return '$dd.$mm.$year';
  }

  /// subtitle всегда: "dd.mm.yy текст"
  /// Между датой и текстом — увеличенный промежуток, как в iOS.
  String get displaySubtitle => '$displayDateToken  $_subtitleText';

  // ───────────────
  // Persist (простая строковая сериализация)
  // ───────────────
  static const String _sep = '||';
  static const String _esc = r'\|';

  String encode() {
    String esc(String s) => s.replaceAll('|', _esc);
    final listJoined = list.map(esc).join('\n');

    return [
      esc(id),
      esc(title),
      year.toString(),
      month.toString(),
      day.toString(),
      listJoined,
      pinned ? '1' : '0', // ✅ новое поле (v3), но decode обратно-совместим
    ].join(_sep);
  }

  static FakeNoteSettings decode(String s) {
    String unesc(String v) => v.replaceAll(_esc, '|');
    final parts = s.split(_sep);

    final id = parts.isNotEmpty ? unesc(parts[0]) : '';
    final title = parts.length > 1 ? unesc(parts[1]) : '';

    final year = parts.length > 2 ? int.tryParse(parts[2]) ?? 2025 : 2025;
    final month = parts.length > 3 ? int.tryParse(parts[3]) ?? 1 : 1;
    final day = parts.length > 4 ? int.tryParse(parts[4]) ?? 10 : 10;

    final listRaw = parts.length > 5 ? parts[5] : '';
    final list = listRaw
        .split('\n')
        .map((e) => unesc(e))
        .where((e) => e.trim().isNotEmpty)
        .toList();

    // ✅ pinned может отсутствовать в старых сохранениях
    final pinned = parts.length > 6 ? (parts[6] == '1') : false;

    return FakeNoteSettings(
      id,
      title,
      list,
      year: year,
      month: month.clamp(1, 12),
      day: day.clamp(1, 31),
      pinned: pinned,
    );
  }

  FakeNoteSettings copyWith({
    String? title,
    List<String>? list,
    int? year,
    int? month,
    int? day,
    bool? pinned,
  }) {
    return FakeNoteSettings(
      id,
      title ?? this.title,
      list ?? this.list,
      year: year ?? this.year,
      month: month ?? this.month,
      day: day ?? this.day,
      pinned: pinned ?? this.pinned,
    );
  }
}

/// Базовые фейковые заметки: правдоподобные записи обычного человека.
/// Подставляемых предметов шаблонов (Ди Каприо, Coca-Cola) здесь нет.
const List<FakeNoteSettings> kBaseFakeNotes = [
  FakeNoteSettings('shopping_nov', 'Список покупок', ['Молоко 2,5%', 'Яйца десяток', 'Сыр', 'Бананы', 'Губки для посуды'], year: 2026, month: 11, day: 18),
  FakeNoteSettings('ny_gifts', 'Подарки на НГ', ['Маме — плед', 'Папе — термокружка', 'Сестре — сертификат', 'Коллегам — конфеты'], year: 2026, month: 11, day: 9),
  FakeNoteSettings('tires', 'Шиномонтаж', ['Переобуться до 1 ноября', 'Записаться на субботу утро', 'Проверить давление'], year: 2026, month: 10, day: 27),
  FakeNoteSettings('workout', 'Тренировка', ['Жим лёжа 4×8', 'Тяга верхнего блока 4×10', 'Присед 4×8', 'Планка 3×1 мин'], year: 2026, month: 10, day: 14),
  FakeNoteSettings('vacation', 'Взять в отпуск', ['Паспорт', 'Зарядки', 'Крем от солнца', 'Плавки', 'Аптечка'], year: 2026, month: 8, day: 3),
  FakeNoteSettings('movies', 'Фильмы посмотреть', ['Дюна 2', 'Оппенгеймер', 'Бегущий по лезвию 2049', 'Интерстеллар'], year: 2026, month: 6, day: 21),
  FakeNoteSettings('syrniki', 'Сырники', ['Творог 500 г', '2 яйца', '3 ст. л. муки', 'Сахар по вкусу', 'Жарить на среднем огне'], year: 2026, month: 3, day: 8),
  FakeNoteSettings('books', 'Книги', ['Атомные привычки', 'Мастер и Маргарита', 'Маленький принц', '451 градус по Фаренгейту'], year: 2026, month: 2, day: 15),
  FakeNoteSettings('repair', 'Ремонт', ['Обои в спальню', 'Плинтус 12 м', 'Розетки 4 шт', 'Позвонить электрику'], year: 2025, month: 9, day: 12),
  FakeNoteSettings('birthday', 'ДР Саши', ['Заказать торт', 'Шарики', 'Кафе на 8 человек'], year: 2025, month: 7, day: 2),
  FakeNoteSettings('summer', 'Планы на лето', ['Море', 'Сдать на права', 'Купить велосипед'], year: 2025, month: 5, day: 20),
  FakeNoteSettings('doctors', 'Врачи', ['Стоматолог 14.03 в 10:30', 'Анализы натощак', 'Окулист'], year: 2025, month: 3, day: 3),
  FakeNoteSettings('moving', 'Переезд', ['Коробки', 'Грузчики на субботу', 'Перенести интернет', 'Забрать ключи'], year: 2024, month: 10, day: 5),
  FakeNoteSettings('car_service', 'ТО машины', ['Масло и фильтр', 'Колодки передние', 'Омывайка'], year: 2024, month: 4, day: 11),
  FakeNoteSettings('coursework', 'Курсовая', ['Введение', 'Глава 1', 'Глава 2', 'Список литературы'], year: 2023, month: 12, day: 1),
];

const List<String> _monthNamesRu = [
  'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
  'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

/// Название месяца 1..12 по-русски, для заголовков секций заметок.
String monthNameRu(int month) =>
    (month >= 1 && month <= 12) ? _monthNamesRu[month - 1] : 'Месяц';
