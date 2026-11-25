import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/settings_screen.dart';

void main() {
  testWidgets('шаблон сохраняется кнопкой сверху, рядом с «удалить»', (tester) async {
    final original = SettingsTemplate('Coca-Cola', '100 продуктов', ['Пиво', 'Хлеб'], selected: true);
    SettingsTemplate? saved;
    var deleted = false;
    bool? result;

    await tester.pumpWidget(CupertinoApp(
      home: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () async {
            result = await Navigator.of(context).push<bool>(CupertinoPageRoute(
              builder: (_) => TemplateFormScreen(
                template: original,
                onSave: (t) => saved = t,
                onDelete: () => deleted = true,
              ),
            ));
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Сверху справа — и корзина, и «Сохранить»; счётчик пунктов.
    final save = find.byKey(const ValueKey('template-save-top'));
    expect(find.byIcon(CupertinoIcons.delete), findsOneWidget);
    expect(tester.getCenter(save).dx, greaterThan(tester.getCenter(find.byIcon(CupertinoIcons.delete)).dx));
    expect(find.text('СПИСОК · 2 ПУНКТА'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('template-title')), 'Новая заметка');
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(deleted, isFalse);
    expect(saved!.title, 'Новая заметка');
    expect(saved!.item, 'Coca-Cola');
    expect(saved!.selected, isTrue, reason: 'выбор для показа не теряется');
  });
}
