import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/settings_screen.dart';

void main() {
  testWidgets('шаблон сохраняется кнопкой сверху, рядом с «удалить»', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings();
    await tester.runAsync(settings.ensureLoaded);
    expect(settings.templates, isNotEmpty);
    final before = settings.templates.length;

    bool? result;
    await tester.pumpWidget(CupertinoApp(
      home: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () async {
            result = await Navigator.of(context).push<bool>(
              CupertinoPageRoute(builder: (_) => TemplateFormScreen(settings, templateIndex: 0)),
            );
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Сверху справа — и корзина, и «Зберегти».
    expect(find.byIcon(CupertinoIcons.delete), findsOneWidget);
    final save = find.byKey(const ValueKey('template-save-top'));
    expect(save, findsOneWidget);
    expect(tester.getCenter(save).dx, greaterThan(tester.getCenter(find.byIcon(CupertinoIcons.delete)).dx));

    await tester.enterText(find.byType(CupertinoTextField).first, 'Новая заметка');
    await tester.runAsync(() async {
      await tester.tap(save);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(result, isTrue, reason: 'форма закрылась после сохранения');
    expect(settings.templates.length, before);
    expect(settings.templates.first.title, 'Новая заметка');
  });
}
