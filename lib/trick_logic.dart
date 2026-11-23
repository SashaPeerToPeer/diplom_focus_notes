// Логика фокуса: скрытый ввод числа и подстановка предмета.
// Без зависимостей от Flutter, чтобы её можно было проверять тестами.

/// Самое большое число, которое можно ввести свайпами (две цифры).
const int kMaxSpectatorNumber = 99;

/// Индекс иконки в сетке 4 колонки → цифра 1..9.
///
/// Цифры — это блок 3×3 в середине сетки:
///   13 14 15 → 1 2 3
///   17 18 19 → 4 5 6
///   21 22 23 → 7 8 9
/// Для остальных позиций возвращает null.
int? digitForIconIndex(int index) {
  const rows = {13: 1, 17: 4, 21: 7};
  for (final entry in rows.entries) {
    final offset = index - entry.key;
    if (offset >= 0 && offset < 3) return entry.value + offset;
  }
  return null;
}

/// Число зрителя по индексам иконок, с которых начат свайп
/// на первой ([firstIndex]) и второй ([secondIndex]) странице.
///
/// - Первая цифра берётся из блока 1..9 первой страницы.
/// - Вторая — из блока второй страницы; позиция 9 там означает 0.
/// - Если первая цифра не попала в блок, число однозначное (вторая цифра).
/// - 0 означает ошибочный ввод: заметки открывать нельзя.
int calculateNoteNumber(int firstIndex, int secondIndex) {
  final first = digitForIconIndex(firstIndex);
  final second = secondIndex == 9 ? 0 : digitForIconIndex(secondIndex);

  if (first != null && second != null) return first * 10 + second;
  if (first == null && second != null && second > 0) return second;
  return 0;
}

/// Копия [list], где под номером [number] (с единицы) стоит [item].
///
/// Если список короче номера, предмет встаёт на последнее место.
/// Пустой список остаётся пустым.
List<String> forceItemIntoList(List<String> list, String item, int number) {
  final result = List<String>.of(list);
  if (result.isEmpty || number < 1) return result;
  final position = number <= result.length ? number - 1 : result.length - 1;
  result[position] = item;
  return result;
}
