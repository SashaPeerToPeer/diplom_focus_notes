import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/notes_screen.dart';

SettingsTemplate _t(String item, String title) =>
    SettingsTemplate(item, title, List.generate(100, (i) => '$title $i'), selected: true);

Future<void> _pumpNotes(WidgetTester tester, {List<List<String>>? lists}) async {
  SharedPreferences.setMockInitialValues({
    'template_entries_v1': jsonEncode([
      _t('Ди Каприо', 'Актёры').toJson(),
      _t('Coca-Cola', 'Бренды').toJson(),
      _t('Париж', 'Города').toJson(),
    ]),
  });
  await AppSettings().loadSettings();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final l = lists ??
      [
        ['Пиво', 'Ди Каприо', 'Вода'],
        ['Сок', 'Coca-Cola'],
        ['Рим', 'Париж'],
      ];
  await tester.pumpWidget(CupertinoApp(home: NotesScreen(myList: l)));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('шаблоны закреплены, третий — в списке, счётчик заметок', (tester) async {
    await _pumpNotes(tester);
    expect(find.text('Закреплено'), findsOneWidget);
    expect(find.text('Актёры'), findsOneWidget);
    expect(find.text('Бренды'), findsOneWidget);
    expect(find.text('Города'), findsOneWidget);
    // «Закреплено» выше обычных шаблонов.
    expect(tester.getTopLeft(find.text('Бренды')).dy, lessThan(tester.getTopLeft(find.text('Города')).dy));
    expect(find.textContaining(RegExp(r'^\d+ замет')), findsWidgets);
  });

  testWidgets('в открытой шаблонной заметке подставленный предмет под своим номером', (tester) async {
    await _pumpNotes(tester);
    await tester.tap(find.text('Актёры'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailScreen), findsOneWidget);
    expect(find.textContaining('2.Ди Каприо'), findsOneWidget);

    // Дата спрятана под шапкой: прокрутка начинается со сдвига.
    final scroll = tester.state<ScrollableState>(
        find.descendant(of: find.byType(NoteDetailScreen), matching: find.byType(Scrollable)));
    expect(scroll.position.pixels, 23);
    // Потянули вниз — дата открылась и осталась.
    await tester.drag(find.textContaining('2.Ди Каприо'), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);

    // Назад кнопкой.
    await tester.tapAt(const Offset(37, 22));
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailScreen), findsNothing);
  });

  testWidgets('свайп назад от левого края закрывает заметку', (tester) async {
    await _pumpNotes(tester);
    await tester.tap(find.text('Бренды'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailScreen), findsOneWidget);
    final g = await tester.startGesture(const Offset(5, 400));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailScreen), findsNothing);
  });

  testWidgets('«Закреплено» сворачивается и разворачивается', (tester) async {
    await _pumpNotes(tester);
    await tester.tap(find.text('Закреплено'));
    await tester.pumpAndSettle();
    expect(find.text('Актёры').hitTestable(), findsNothing);
    await tester.tap(find.text('Закреплено'));
    await tester.pumpAndSettle();
    expect(find.text('Актёры').hitTestable(), findsOneWidget);
  });

  testWidgets('пустая новая заметка появляется в «Сегодня» и исчезает', (tester) async {
    await _pumpNotes(tester);
    final countBefore = find.textContaining(RegExp(r'^\d+ замет')).evaluate().first.widget as Text;
    await tester.tapAt(const Offset(390 - 27 - 24, 844 - 12 - 24));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);

    await tester.tapAt(const Offset(37, 22));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Новая заметка'), findsOneWidget);
    expect(find.text('Сегодня'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Новая заметка'), findsNothing);
    final countAfter = find.textContaining(RegExp(r'^\d+ замет')).evaluate().first.widget as Text;
    expect(countAfter.data, countBefore.data);
  });

  testWidgets('новая заметка с текстом остаётся в списке', (tester) async {
    await _pumpNotes(tester);
    await tester.tapAt(const Offset(390 - 27 - 24, 844 - 12 - 24));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), 'Покупки\nхлеб');
    await tester.pump();
    await tester.tapAt(const Offset(37, 22));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Покупки'), findsOneWidget);
    expect(find.textContaining('хлеб'), findsOneWidget);
  });

  testWidgets('меню «…» открывается и закрывается тапом мимо', (tester) async {
    await _pumpNotes(tester);
    await tester.tapAt(const Offset(390 - 15 - 22, 22));
    await tester.pumpAndSettle();
    expect(find.text('Показать как галерею'), findsOneWidget);
    expect(find.text('Группировать по дате'), findsOneWidget);
    await tester.tapAt(const Offset(40, 600));
    await tester.pumpAndSettle();
    expect(find.text('Показать как галерею'), findsNothing);
  });
}
