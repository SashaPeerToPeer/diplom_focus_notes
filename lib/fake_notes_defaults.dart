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

  /// Закреплено (кроме buy_water, которое закреплено логикой в NotesScreen)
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

/// Базовые фейковые заметки (id важны: buy_water — закреплённая)
const List<FakeNoteSettings> kBaseFakeNotes = [
  FakeNoteSettings(
    'buy_water',
    'Купити води',
    ['Купити води'],
    year: 2024,
    month: 6,
    day: 11,
    pinned: true, // можно, но не обязательно
  ),

  FakeNoteSettings(
    'new_ideas',
    'Новые идеи',
    ['Планы на год', 'Развитие проекта', 'Личные цели'],
    year: 2026,
    month: 1,
    day: 5,
  ),
  FakeNoteSettings(
    'meeting',
    'Встреча',
    ['Обсуждение проекта', 'Повестка дня', 'Участники'],
    year: 2026,
    month: 1,
    day: 12,
  ),
  FakeNoteSettings(
    'note_2026',
    'Заметка',
    ['Важная информация', 'Детали', 'Дополнительно'],
    year: 2026,
    month: 1,
    day: 15,
  ),

  FakeNoteSettings(
    'plan_day',
    'План на день',
    ['Задача 1', 'Задача 2', 'Задача 3'],
    year: 2025,
    month: 3,
    day: 15,
  ),
  FakeNoteSettings(
    'recipe',
    'Рецепт',
    ['Ингредиенты', 'Инструкции', 'Время приготовления'],
    year: 2025,
    month: 5,
    day: 20,
  ),
  FakeNoteSettings(
    'shopping',
    'Покупки',
    ['Молоко', 'Хлеб', 'Яйца'],
    year: 2025,
    month: 8,
    day: 10,
  ),

  FakeNoteSettings(
    'project_ideas',
    'Идеи проекта',
    ['Концепция', 'Технологии', 'Сроки'],
    year: 2024,
    month: 2,
    day: 5,
  ),
  FakeNoteSettings(
    'team_meeting',
    'Встреча с командой',
    ['Повестка', 'Участники', 'Решения'],
    year: 2024,
    month: 4,
    day: 15,
  ),
  FakeNoteSettings(
    'milk_buy',
    'Закупка',
    ['Молоко'],
    year: 2024,
    month: 6,
    day: 10,
  ),
  FakeNoteSettings(
    'personal',
    'Личные дела',
    ['Дело 1', 'Дело 2'],
    year: 2024,
    month: 9,
    day: 22,
  ),

  FakeNoteSettings(
    'archive',
    'Архив',
    ['Заметка 1', 'Заметка 2', 'Заметка 3'],
    year: 2023,
    month: 11,
    day: 10,
  ),
  FakeNoteSettings(
    'plans',
    'Планы',
    ['План 1', 'План 2'],
    year: 2023,
    month: 12,
    day: 25,
  ),
];

const List<String> _monthNamesRu = [
  'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
  'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

/// Название месяца 1..12 по-русски, для заголовков секций заметок.
String monthNameRu(int month) =>
    (month >= 1 && month <= 12) ? _monthNamesRu[month - 1] : 'Месяц';
