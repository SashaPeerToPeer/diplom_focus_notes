import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/trick_logic.dart';

/// Индекс иконки для цифры 1..9 (блок 3×3 в сетке 4 колонки).
int iconFor(int digit) => const [13, 14, 15, 17, 18, 19, 21, 22, 23][digit - 1];

/// Индекс иконки второй страницы для цифры 0..9.
int secondIconFor(int digit) => digit == 0 ? 9 : iconFor(digit);

void main() {
  group('digitForIconIndex', () {
    test('блок 3×3 даёт цифры 1..9', () {
      for (var d = 1; d <= 9; d++) {
        expect(digitForIconIndex(iconFor(d)), d);
      }
    });

    test('остальные позиции не цифры', () {
      final digits = {13, 14, 15, 17, 18, 19, 21, 22, 23};
      for (var i = 0; i < 24; i++) {
        if (!digits.contains(i)) expect(digitForIconIndex(i), isNull, reason: 'index $i');
      }
    });
  });

  group('calculateNoteNumber', () {
    test('все двузначные числа 10..99', () {
      for (var n = 10; n <= 99; n++) {
        expect(calculateNoteNumber(iconFor(n ~/ 10), secondIconFor(n % 10)), n, reason: 'n=$n');
      }
    });

    test('однозначные 1..9, если первая цифра не введена', () {
      for (var n = 1; n <= 9; n++) {
        expect(calculateNoteNumber(0, iconFor(n)), n);
      }
    });

    test('ошибочный ввод даёт 0', () {
      expect(calculateNoteNumber(0, 0), 0); // ничего не введено
      expect(calculateNoteNumber(0, 9), 0); // только «0» на второй странице
      expect(calculateNoteNumber(iconFor(5), 0), 0); // вторая цифра мимо блока
      expect(calculateNoteNumber(9, iconFor(3)), 3); // позиция 9 на первой странице — не цифра
    });
  });

  group('forceItemIntoList', () {
    final list = List.generate(20, (i) => 'п${i + 1}');

    test('ставит предмет под номером и не меняет исходный список', () {
      final result = forceItemIntoList(list, 'X', 15);
      expect(result[14], 'X');
      expect(result.length, 20);
      expect(list[14], 'п15');
    });

    test('номер больше длины — предмет на последнем месте', () {
      expect(forceItemIntoList(list, 'X', 73).last, 'X');
    });

    test('пустой список и номер 0 не падают', () {
      expect(forceItemIntoList(const [], 'X', 5), isEmpty);
      expect(forceItemIntoList(list, 'X', 0), list);
    });
  });
}
