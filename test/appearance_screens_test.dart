import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/appearance_screen.dart';
import 'package:untitled1/home_defaults.dart';
import 'package:untitled1/icons_editor_screen.dart';
import 'package:untitled1/image_pick.dart';

import 'test_images.dart';

/// Подставной выбор фото: отдаёт заданные байты и запоминает, для чего звали.
class _FakePicker {
  _FakePicker(this.bytes);
  Uint8List? bytes;
  final calls = <PickPurpose>[];
  Future<Uint8List?> call(PickPurpose p) async {
    calls.add(p);
    return bytes;
  }
}

Future<void> _pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(414, 896);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Экран открывается поверх «меню», чтобы проверять уход назад.
  await tester.pumpWidget(CupertinoApp(
    home: Builder(
      builder: (context) => CupertinoButton(
        onPressed: () => Navigator.of(context).push(CupertinoPageRoute(builder: (_) => screen)),
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

ImageProvider _imageOf(WidgetTester tester, String key) =>
    tester.widget<Image>(find.byKey(ValueKey(key))).image;

/// Прокрутить список до [finder] (кнопки ниже экрана ещё не построены).
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 150, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  final state = tester.state<NavigatorState>(find.byType(Navigator).first);
  state.maybePop();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppearanceStore.instance.load();
  });

  group('Доп. настройки', () {
    testWidgets('выбрать обои → превью сразу, «Сохранить» → в хранилище; сброс', (tester) async {
      final picker = _FakePicker(kTestPng);
      await _pumpScreen(tester, AppearanceScreen(pickImage: picker.call));

      expect(_imageOf(tester, 'wallpaper-preview'), isA<AssetImage>());
      await tester.tap(find.text('Выбрать фото').first);
      await tester.pumpAndSettle();
      expect(picker.calls, [PickPurpose.wallpaper]);
      expect((_imageOf(tester, 'wallpaper-preview') as MemoryImage).bytes, kTestPng);
      expect(AppearanceStore.instance.value.wallpaper, isNull, reason: 'до «Сохранить» ничего не меняется');

      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(AppearanceStore.instance.value.wallpaper, kTestPng);
      expect(find.text('Сохранено ✓'), findsOneWidget);

      // Сброс к стандартным обоям — тоже после «Сохранить».
      await tester.tap(find.text('Сбросить').first);
      await tester.pumpAndSettle();
      expect(_imageOf(tester, 'wallpaper-preview'), isA<AssetImage>());
      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(AppearanceStore.instance.value.wallpaper, isNull);
    });

    testWidgets('фото на 1-м экране меняется отдельно от обоев', (tester) async {
      final picker = _FakePicker(kTestPng2);
      await _pumpScreen(tester, AppearanceScreen(pickImage: picker.call));

      await _scrollTo(tester, find.textContaining('Обрезается до квадрата'));
      await tester.tap(find.text('Выбрать фото').last);
      await tester.pumpAndSettle();
      expect(picker.calls, [PickPurpose.photoWidget]);
      expect((_imageOf(tester, 'photo-widget-preview') as MemoryImage).bytes, kTestPng2);
      expect(_imageOf(tester, 'wallpaper-preview'), isA<AssetImage>());
    });

    testWidgets('уход без сохранения спрашивает; «Не сохранять» ничего не меняет', (tester) async {
      await _pumpScreen(tester, AppearanceScreen(pickImage: _FakePicker(kTestPng).call));
      await tester.tap(find.text('Выбрать фото').first);
      await tester.pumpAndSettle();

      await _back(tester);
      expect(find.text('Сохранить изменения?'), findsOneWidget);
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();

      expect(find.text('open'), findsOneWidget, reason: 'вернулись в меню');
      expect(AppearanceStore.instance.value.wallpaper, isNull);
    });

    testWidgets('отмена выбора фото ничего не меняет', (tester) async {
      await _pumpScreen(tester, AppearanceScreen(pickImage: _FakePicker(null).call));
      await tester.tap(find.text('Выбрать фото').first);
      await tester.pumpAndSettle();
      expect(_imageOf(tester, 'wallpaper-preview'), isA<AssetImage>());
      await _back(tester);
      expect(find.text('open'), findsOneWidget, reason: 'нечего сохранять — без вопроса');
    });
  });

  group('Иконки на экранах', () {
    final reminders = kPage1Icons[5]; // ячейка 13 — цифра 1

    testWidgets('своя картинка и подпись, отметка «изменено», сохранение', (tester) async {
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));

      // Подсказка для фокусника: у ячеек с цифрами видно цифру.
      expect(find.textContaining('цифра 1'), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('icon-tile-${reminders.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать картинку'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('icon-tile-${reminders.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить подпись'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('icon-label-field')), 'Задачи');
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();

      expect(find.textContaining('своя картинка'), findsOneWidget);
      expect(find.text('Задачи'), findsWidgets);
      expect(AppearanceStore.instance.value.iconLabels, isEmpty, reason: 'до «Сохранить» ничего не меняется');

      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      final look = AppearanceStore.instance.value;
      expect(look.iconLabel(reminders), 'Задачи');
      expect(look.iconImages[reminders.id], kTestPng);
    });

    testWidgets('сброс одной иконки и всех иконок', (tester) async {
      await tester.runAsync(() => AppearanceStore.instance.save(AppearanceData(
            iconImages: {reminders.id: kTestPng},
            iconLabels: {reminders.id: 'Задачи', kDockIcons.first.id: 'Звонки'},
          )));
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));

      await tester.tap(find.byKey(ValueKey('icon-tile-${reminders.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить к стандартной'));
      await tester.pumpAndSettle();
      expect(find.text(reminders.label), findsWidgets);

      await _scrollTo(tester, find.text('Сбросить все иконки'));
      await tester.tap(find.text('Сбросить все иконки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      final look = AppearanceStore.instance.value;
      expect(look.iconImages, isEmpty);
      expect(look.iconLabels, isEmpty);
    });

    testWidgets('вкладка «Док» показывает иконки дока', (tester) async {
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));
      await tester.tap(find.text('Док'));
      await tester.pumpAndSettle();
      for (final icon in kDockIcons) {
        expect(find.byKey(ValueKey('icon-tile-${icon.id}')), findsOneWidget);
      }
    });
  });
}
