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

Future<void> _scrollTop(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
  await tester.pumpAndSettle();
}

/// Нажать на плитку места в списке (сначала прокрутить к ней).
Future<void> _tapTile(WidgetTester tester, HomeIcon slot) async {
  final tile = find.byKey(ValueKey('icon-tile-${slot.id}'));
  await _scrollTo(tester, tile);
  await tester.tap(tile);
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

      await _tapTile(tester, reminders);
      await tester.tap(find.text('Выбрать картинку'));
      await tester.pumpAndSettle();

      await _tapTile(tester, reminders);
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

      await _tapTile(tester, reminders);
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

    Future<void> save(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    Finder badges() => find.byWidgetPredicate(
          (w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('digit-badge-'),
        );

    testWidgets('«Выбрать из стандартных»: повтор не даёт сохранить', (tester) async {
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));
      final instagram = kPage2Icons[0];

      // На место «Нагадування» (цифра 1) — Instagram со второго экрана.
      await _tapTile(tester, reminders);
      await tester.tap(find.text('Выбрать из стандартных'));
      await tester.pumpAndSettle();
      expect(find.text('Стандартные иконки'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(ValueKey('std-icon-${instagram.id}')), 150,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.byKey(ValueKey('std-icon-${instagram.id}')));
      await tester.pumpAndSettle();

      final tile = find.byKey(ValueKey('icon-tile-${reminders.id}'));
      expect(find.descendant(of: tile, matching: find.text('Instagram')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.textContaining('цифра 1 · повтор')), findsOneWidget);
      await _scrollTop(tester);
      expect(find.byKey(const ValueKey('duplicates-warning')), findsOneWidget);

      await save(tester);
      expect(find.text('Нельзя сохранить'), findsOneWidget);
      expect(find.textContaining('«Instagram» — Экран 1, Экран 2'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(AppearanceStore.instance.value.slots, isEmpty, reason: 'с повтором ничего не сохранилось');

      // На втором экране на место Instagram ставим «Нагадування» — повтора нет.
      await tester.tap(find.text('Экран 2'));
      await tester.pumpAndSettle();
      await _tapTile(tester, instagram);
      await tester.tap(find.text('Выбрать из стандартных'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('std-icon-${reminders.id}')));
      await tester.pumpAndSettle();
      await _scrollTop(tester);
      expect(find.byKey(const ValueKey('duplicates-warning')), findsNothing);

      await save(tester);
      expect(AppearanceStore.instance.value.slots, {reminders.id: instagram.id, instagram.id: reminders.id});
    });

    testWidgets('перетаскивание на превью меняет иконки местами', (tester) async {
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));
      final faceTime = kPage1Icons[0];
      final clock = kPage1Icons[6];

      final gesture = await tester.startGesture(tester.getCenter(find.byKey(ValueKey('preview-slot-${faceTime.id}'))));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(tester.getCenter(find.byKey(ValueKey('preview-slot-${clock.id}'))));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byKey(ValueKey('icon-tile-${clock.id}')), matching: find.text('FaceTime')),
        findsOneWidget,
      );
      expect(find.textContaining('цифра 2 · вместо «${clock.label}»'), findsOneWidget);

      await save(tester);
      expect(AppearanceStore.instance.value.slots, {clock.id: faceTime.id, faceTime.id: clock.id});
    });

    testWidgets('«Показать цифры» — квадратики с цифрами на превью', (tester) async {
      await _pumpScreen(tester, IconsEditorScreen(pickImage: _FakePicker(kTestPng).call));
      Finder badge(HomeIcon slot) => find.byKey(ValueKey('digit-badge-${slot.id}'));

      expect(badges(), findsNothing);
      await tester.tap(find.byKey(const ValueKey('digits-switch')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: badge(reminders), matching: find.text('1')), findsOneWidget);
      expect(badges(), findsNWidgets(9));

      await tester.tap(find.text('Экран 2'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: badge(kPage2Icons[9]), matching: find.text('0')), findsOneWidget);
      expect(badges(), findsNWidgets(10));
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
