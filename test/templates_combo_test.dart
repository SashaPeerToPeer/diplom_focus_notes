import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/fake_notes_settings_screen.dart';
import 'package:untitled1/settings_screen.dart';

SettingsTemplate _t(String item, String title, {bool selected = false}) =>
    SettingsTemplate(item, title, List.generate(100, (i) => '$title $i'), selected: selected);

Future<AppSettings> _settingsWith(List<TemplateEntry> entries) async {
  SharedPreferences.setMockInitialValues({
    'template_entries_v1': jsonEncode([for (final e in entries) e.toJson()]),
  });
  final s = AppSettings();
  await s.loadSettings();
  return s;
}

Future<void> _pumpSettings(WidgetTester tester) async {
  tester.view.physicalSize = const Size(414, 896);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const CupertinoApp(home: SettingsScreen()));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

Future<List<TemplateEntry>> _reloaded() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = jsonDecode(prefs.getString('template_entries_v1')!) as List;
  return [for (final e in raw) TemplateEntry.fromJson(e)!];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('модель', () {
    test('заметки для показа: шаблон — одна, комбо — все его шаблоны по порядку', () async {
      final s = await _settingsWith([
        _t('Пицца', 'Еда'),
        TemplateCombo(title: 'Ди Каприо + Coca-Cola', templates: [_t('Ди Каприо', 'Актёры'), _t('Coca-Cola', 'Продукты')], selected: true),
        _t('Москва', 'Города', selected: true),
      ]);
      expect([for (final n in s.selectedNotes) n.template.title], ['Актёры', 'Продукты', 'Города']);
      expect(s.selectedNotes.first.combo!.title, 'Ди Каприо + Coca-Cola');
      expect(s.selectedNotes.last.combo, isNull);
    });

    test('перенос из старого формата: шаблоны и выбор сохраняются', () async {
      final a = _t('Ди Каприо', 'Актёры');
      final b = _t('Coca-Cola', 'Продукты');
      SharedPreferences.setMockInitialValues({
        'templates': [a.encode(), b.encode()],
        'templates_selected_keys': [b.key],
      });
      final s = AppSettings();
      await s.loadSettings();
      expect([for (final t in s.templates) t.title], ['Актёры', 'Продукты']);
      expect([for (final t in s.selectedTemplates) t.title], ['Продукты']);
      expect((await SharedPreferences.getInstance()).getString('template_entries_v1'), isNotNull);
    });

    test('комбо из одного шаблона при загрузке становится шаблоном', () async {
      final s = await _settingsWith([TemplateCombo(title: 'X', templates: [_t('A', 'a')])]);
      expect(s.entries.single, isA<SettingsTemplate>());
    });
  });

  group('экран шаблонов', () {
    testWidgets('копировать шаблон', (tester) async {
      final s = await tester.runAsync(() => _settingsWith([_t('Ди Каприо', 'Актёры')]));
      await _pumpSettings(tester);
      await tester.tap(find.byKey(ValueKey('copy-${s!.entries.first.hashCode}')));
      await tester.pumpAndSettle();
      expect(find.text('Актёры (копия) · 100 пунктов'), findsOneWidget);
      final saved = await tester.runAsync(_reloaded);
      expect([for (final e in saved!) (e as SettingsTemplate).title], ['Актёры', 'Актёры (копия)']);
    });

    testWidgets('«Выбрать» → два шаблона → «Объединить в комбо» с названием и описанием', (tester) async {
      await tester.runAsync(() => _settingsWith([
            _t('Ди Каприо', '100 актеров', selected: true),
            _t('Пицца', 'Еда'),
            _t('Coca-Cola', '100 продуктов', selected: true),
          ]));
      await _pumpSettings(tester);

      await tester.tap(find.byKey(const ValueKey('select-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ди Каприо'));
      await tester.pump();
      expect(tester.widget<CupertinoButton>(find.byKey(const ValueKey('combine-button'))).onPressed, isNull,
          reason: 'нужно хотя бы два');
      await tester.tap(find.text('Coca-Cola'));
      await tester.pump();
      expect(find.text('Объединить в комбо (2)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('combine-button')));
      await tester.pumpAndSettle();

      // Название по умолчанию — предметы, его можно поменять.
      expect(find.text('Ди Каприо + Coca-Cola'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('combo-title-field')), 'Дикаприо кокакола');
      await tester.enterText(find.byKey(const ValueKey('combo-desc-field')), 'Актёр и напиток');
      await tester.tap(find.text('Объединить'));
      await tester.pumpAndSettle();

      expect(find.text('КОМБО'), findsOneWidget);
      expect(find.text('Ди Каприо · 100 актеров'), findsOneWidget);
      expect(find.text('Coca-Cola · 100 продуктов'), findsOneWidget);
      final saved = await tester.runAsync(_reloaded);
      final combo = saved!.first as TemplateCombo;
      expect(combo.title, 'Дикаприо кокакола');
      expect(combo.description, 'Актёр и напиток');
      expect(combo.selected, isTrue, reason: 'шаблоны были включены — комбо включено');
      expect([for (final t in combo.templates) t.item], ['Ди Каприо', 'Coca-Cola']);
      expect((saved[1] as SettingsTemplate).item, 'Пицца');
    });

    testWidgets('нажатие включает комбо для показа (синее); выбор сохраняется сразу', (tester) async {
      await tester.runAsync(() => _settingsWith([
            TemplateCombo(title: 'Комбо', templates: [_t('A', 'a'), _t('B', 'b')]),
          ]));
      await _pumpSettings(tester);
      await tester.tap(find.text('A · a'));
      await tester.pumpAndSettle();
      final saved = await tester.runAsync(_reloaded);
      expect(saved!.single.selected, isTrue);
    });

    testWidgets('порядок меняется перетаскиванием за ручку', (tester) async {
      await tester.runAsync(() => _settingsWith([_t('Первый', '1'), _t('Второй', '2'), _t('Третий', '3')]));
      await _pumpSettings(tester);
      final handles = find.byIcon(CupertinoIcons.line_horizontal_3);
      final step = tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.at(0)).dy;
      final gesture = await tester.startGesture(tester.getCenter(handles.at(0)));
      await tester.pump(const Duration(milliseconds: 100));
      // На одну карточку вниз (чуть дальше середины следующей).
      for (var k = 0; k < 10; k++) {
        await gesture.moveBy(Offset(0, step * 0.11));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      final saved = await tester.runAsync(_reloaded);
      expect([for (final e in saved!) (e as SettingsTemplate).item], ['Второй', 'Первый', 'Третий']);
    });
  });

  group('экран комбо', () {
    Future<void> openCombo(WidgetTester tester) async {
      await _pumpSettings(tester);
      final combo = AppSettings().entries.whereType<TemplateCombo>().first;
      await tester.tap(find.byKey(ValueKey('edit-${combo.hashCode}')));
      await tester.pumpAndSettle();
    }

    testWidgets('два шаблона — убрать нельзя; добавить из списка, убрать — вернётся в список', (tester) async {
      await tester.runAsync(() => _settingsWith([
            TemplateCombo(title: 'Комбо', templates: [_t('A', 'a'), _t('B', 'b')]),
            _t('C', 'c'),
          ]));
      await openCombo(tester);

      expect(tester.widget<CupertinoButton>(find.byKey(const ValueKey('combo-remove-0'))).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('combo-add-template')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('c — C'));
      await tester.pumpAndSettle();
      // Теперь три — первый можно убрать.
      await tester.tap(find.byKey(const ValueKey('combo-remove-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('combo-save')));
      await tester.pumpAndSettle();

      final saved = await tester.runAsync(_reloaded);
      final combo = saved!.first as TemplateCombo;
      expect([for (final t in combo.templates) t.item], ['B', 'C']);
      expect([for (final e in saved.skip(1)) (e as SettingsTemplate).item], ['A'], reason: 'A вернулся, C ушёл в комбо');
    });

    testWidgets('правка шаблона внутри комбо не возвращает его старую версию в список', (tester) async {
      await tester.runAsync(() => _settingsWith([
            TemplateCombo(title: 'Комбо', templates: [_t('A', 'a'), _t('B', 'b')]),
          ]));
      await openCombo(tester);
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('template-item')), 'A2');
      await tester.tap(find.byKey(const ValueKey('template-save-top')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('combo-save')));
      await tester.pumpAndSettle();
      final saved = await tester.runAsync(_reloaded);
      expect(saved!.length, 1);
      expect([for (final t in (saved.single as TemplateCombo).templates) t.item], ['A2', 'B']);
    });

    testWidgets('копировать и разобрать комбо', (tester) async {
      await tester.runAsync(() => _settingsWith([
            TemplateCombo(title: 'Комбо', templates: [_t('A', 'a'), _t('B', 'b')], selected: true),
          ]));
      await openCombo(tester);
      await tester.tap(find.byKey(const ValueKey('combo-copy')));
      await tester.pumpAndSettle();
      var saved = await tester.runAsync(_reloaded);
      expect([for (final e in saved!) (e as TemplateCombo).title], ['Комбо', 'Комбо (копия)']);

      await openCombo(tester);
      await tester.tap(find.byKey(const ValueKey('combo-split')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Разобрать'));
      await tester.pumpAndSettle();
      saved = await tester.runAsync(_reloaded);
      expect(saved![0], isA<SettingsTemplate>());
      expect(saved[0].selected, isTrue, reason: 'комбо было включено — шаблоны остались включены');
      expect([(saved[0] as SettingsTemplate).item, (saved[1] as SettingsTemplate).item, (saved[2] as TemplateCombo).title],
          ['A', 'B', 'Комбо (копия)']);
    });
  });

  testWidgets('фейковые заметки: заметки из комбо — синие, из шаблона — зелёные', (tester) async {
    await tester.runAsync(() => _settingsWith([
          TemplateCombo(title: 'Дикаприо кокакола', templates: [_t('Ди Каприо', '100 актеров'), _t('Coca-Cola', '100 продуктов')], selected: true),
          _t('Москва', 'Города', selected: true),
        ]));
    tester.view.physicalSize = const Size(414, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CupertinoApp(home: FakeNotesSettingsScreen(AppSettings())));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Комбо «Дикаприо кокакола» · предмет: Ди Каприо'), findsOneWidget);
    expect(find.text('Комбо «Дикаприо кокакола» · предмет: Coca-Cola'), findsOneWidget);
    expect(find.text('Шаблон · предмет: Москва'), findsOneWidget);
    final blue = tester.widget<Text>(find.text('100 актеров'));
    expect(blue.style!.color, CupertinoColors.systemBlue);
    final green = tester.widget<Text>(find.text('Города'));
    expect(green.style!.color, CupertinoColors.systemGreen);
  });
}
