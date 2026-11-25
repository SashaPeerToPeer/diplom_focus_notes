import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/home_defaults.dart';
import 'package:untitled1/home_screen.dart';
import 'package:untitled1/icon_scale_route.dart';
import 'package:untitled1/notes_screen.dart';

import 'test_images.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppearanceStore.instance.load();
  });

  test('без своих настроек — значения из home_defaults.dart', () {
    final look = AppearanceStore.instance.value;
    expect((look.wallpaperImage as AssetImage).assetName, kDefaultWallpaperAsset);
    expect((look.photoWidgetImage as AssetImage).assetName, kDefaultPhotoWidgetAsset);
    final icon = kPage1Icons.first;
    expect((look.iconImage(icon) as AssetImage).assetName, icon.asset);
    expect(look.iconLabel(icon), icon.label);
    expect(look.isUserIcon(icon), isFalse);
    expect(look.freeIcons, isEmpty, reason: 'стандартно все иконки стоят на экранах');
  });

  test('сохранённое переживает перезапуск, сброс возвращает по умолчанию', () async {
    final icon = kPage2Icons[13];
    // Старый формат: замена прямо у стандартной иконки.
    await AppearanceStore.instance.save(AppearanceData(
      wallpaper: kTestPng,
      photoWidget: kTestPng2,
      iconImages: {icon.id: kTestPng, kNotesIconId: kTestPng2},
      iconLabels: {icon.id: 'Мой банк', kNotesIconId: 'Заметки'},
    ));

    // «Перезапуск»: заново читаем из хранилища — замена становится моей
    // иконкой на том же месте, стандартная не меняется и свободна.
    await AppearanceStore.instance.load();
    var look = AppearanceStore.instance.value;
    expect((look.wallpaperImage as MemoryImage).bytes, kTestPng);
    expect((look.photoWidgetImage as MemoryImage).bytes, kTestPng2);
    final mine = look.placed(icon);
    expect(look.isUserIcon(mine), isTrue);
    expect(look.iconImage(mine), isA<MemoryImage>());
    expect(look.iconLabel(mine), 'Мой банк');
    expect(look.iconImage(icon), isA<AssetImage>());
    expect(look.iconLabel(icon), icon.label);
    expect(look.freeIcons, [icon]);
    // У «Нотаток» подпись остаётся, картинка — нет.
    expect(look.iconLabel(kPage3Icons.first), 'Заметки');
    expect(look.iconImage(kPage3Icons.first), isA<AssetImage>());
    expect(look.page3Icons.first.id, kNotesIconId);

    // Сброс всего.
    await AppearanceStore.instance.save(AppearanceData.empty);
    await AppearanceStore.instance.load();
    look = AppearanceStore.instance.value;
    expect(look.wallpaperImage, isA<AssetImage>());
    expect(look.iconLabel(icon), icon.label);
  });

  testWidgets('главный экран сразу показывает своё оформление после сохранения', (tester) async {
    tester.view.physicalSize = const Size(414, 896);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
    await tester.pump();
    expect(find.text('FaceTime'), findsOneWidget);

    final faceTime = kPage1Icons.first;
    await tester.runAsync(() => AppearanceStore.instance.save(AppearanceData(
          wallpaper: kTestPng,
          userIcons: {'u_ft': faceTime.id},
          iconImages: {'u_ft': kTestPng2},
          iconLabels: {'u_ft': 'Видеозвонок'},
          slots: {faceTime.id: 'u_ft'},
        )));
    await tester.pump();

    expect(find.text('FaceTime'), findsNothing);
    expect(find.text('Видеозвонок'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage && (w.image as MemoryImage).bytes == kTestPng2),
      findsOneWidget,
    );
  });

  group('расстановка иконок', () {
    final faceTime = kPage1Icons[0]; // ячейка 8, не цифра
    final clock = kPage1Icons[6]; // ячейка 14 — цифра 2

    test('сохраняется, переживает перезапуск; неизвестные id пропускаются', () async {
      await AppearanceStore.instance.save(AppearanceData(slots: {clock.id: faceTime.id}));
      expect(AppearanceStore.instance.value.placed(clock), faceTime);

      SharedPreferences.setMockInitialValues({
        'appearance_slots': '{"${clock.id}":"${faceTime.id}","${faceTime.id}":"${clock.id}","p1_tv":"нет такой"}',
      });
      await AppearanceStore.instance.load();
      final look = AppearanceStore.instance.value;
      expect(look.placed(clock), faceTime);
      expect(look.placed(faceTime), clock);
      expect(look.placed(kPage1Icons[7]), kPage1Icons[7], reason: 'неизвестный id → стандартная');
      expect(look.isSlotChanged(clock), isTrue);
      expect(look.isSlotChanged(kPage1Icons[7]), isFalse);
    });

    test('повторы ищутся на экранах 1–3, док не в счёт', () {
      expect(AppearanceData.empty.duplicates(), isEmpty);

      final withDup = AppearanceData(slots: {kPage2Icons[0].id: faceTime.id});
      expect(withDup.duplicates(), {
        faceTime: ['Экран 1', 'Экран 2'],
      });

      final withDock = AppearanceData(slots: {kDockIcons[0].id: faceTime.id, kPage2Icons[0].id: kDockIcons[1].id});
      expect(withDock.duplicates(), isEmpty);
    });

    testWidgets('на главном экране иконка стоит на новом месте и даёт цифру места', (tester) async {
      tester.view.physicalSize = const Size(414, 896);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => AppearanceStore.instance.save(
            AppearanceData(slots: {clock.id: faceTime.id, faceTime.id: clock.id}),
          ));
      first = 0;
      second = 0;
      await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
      await tester.pump();

      final faceTimeLabel = find.text('FaceTime');
      final clockLabel = find.text(clock.label);
      // FaceTime — в третьей колонке четвёртого ряда (место «Годинника»).
      expect(tester.getCenter(faceTimeLabel).dy, greaterThan(tester.getCenter(clockLabel).dy));
      expect(tester.getCenter(faceTimeLabel).dx, greaterThan(tester.getCenter(clockLabel).dx));

      final faceTimeIcon = find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == faceTime.asset,
      );
      await tester.timedDrag(faceTimeIcon, const Offset(-300, 0), const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(first, 14, reason: 'цифра 2 — по месту, а не по иконке');
    });
  });

  test('мои иконки без своей картинки (прошлая версия) снова становятся стандартными', () async {
    final faceTime = kPage1Icons[0];
    SharedPreferences.setMockInitialValues({
      'appearance_user_icons': '{"u_a":"${faceTime.id}","u_b":""}',
      'appearance_icon_labels': '{"u_a":"Видео"}',
      'appearance_slots': '{"${faceTime.id}":"u_a"}',
      'appearance_page3': '["$kNotesIconId","u_b"]',
    });
    await AppearanceStore.instance.load();
    final look = AppearanceStore.instance.value;
    expect(look.userIcons, isEmpty);
    expect(look.placed(faceTime), faceTime);
    expect(look.iconLabel(faceTime), 'Видео');
    expect(look.page3, [kNotesIconId], reason: 'пустая моя иконка без картинки убирается');
  });

  test('повтор — это одинаковая картинка, подпись не важна', () {
    final look = AppearanceData(
      userIcons: const {'u_1': '', 'u_2': ''},
      iconImages: {'u_1': kTestPng, 'u_2': kTestPng},
      iconLabels: const {'u_1': 'А', 'u_2': 'Б', 'p1_facetime': 'Видео'},
    ).copyWith(page3: [kNotesIconId, 'u_1', 'u_2']);
    expect(look.duplicates().values.single, ['Экран 3', 'Экран 3']);
    final other = look.copyWith(iconImages: {'u_1': kTestPng, 'u_2': kTestPng2});
    expect(other.duplicates(), isEmpty);
  });

  group('третий экран', () {
    final safari = kDockIcons[1];
    final camera = kDockIcons[3];

    test('список приводится в порядок: «Нотатки» всегда ровно одни', () {
      expect(AppearanceData.normalizePage3(kDefaultPage3), isNull, reason: 'как стандартный');
      expect(AppearanceData.normalizePage3([safari.id]), [kNotesIconId, safari.id]);
      expect(
        AppearanceData.normalizePage3([safari.id, kNotesIconId, 'нет такой', kNotesIconId]),
        [safari.id, kNotesIconId],
      );
      expect(AppearanceData.normalizePage3(List.filled(30, safari.id))!.length, kMaxIconsPerPage);
    });

    test('сохраняется; «Нотатки» нельзя поставить на экраны 1, 2 и в док', () async {
      await AppearanceStore.instance.save(AppearanceData.empty.copyWith(page3: [safari.id, kNotesIconId]));
      expect(AppearanceStore.instance.value.page3Icons, [safari, kPage3Icons.first]);

      SharedPreferences.setMockInitialValues({
        'appearance_page3': '["${safari.id}"]',
        'appearance_slots': '{"${kPage1Icons[0].id}":"$kNotesIconId"}',
      });
      await AppearanceStore.instance.load();
      final look = AppearanceStore.instance.value;
      expect([for (final i in look.page3Icons) i.id], [kNotesIconId, safari.id]);
      expect(look.slots, isEmpty);
    });

    test('повторы учитывают третий экран', () {
      final look = AppearanceData.empty.copyWith(page3: [kNotesIconId, kPage1Icons[0].id, camera.id]);
      expect(look.duplicates(), {
        kPage1Icons[0]: ['Экран 1', 'Экран 3'],
      });
    });

    testWidgets('заметки открывают только «Нотатки», с любой ячейки, и анимация идёт от них', (tester) async {
      tester.view.physicalSize = const Size(414, 896);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => AppearanceStore.instance.save(
            AppearanceData.empty.copyWith(page3: [safari.id, camera.id, kPage1Icons[1].id, kNotesIconId]),
          ));
      first = 13;
      second = 18;
      await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
      await tester.pump();
      tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(2);
      await tester.pumpAndSettle();

      // Иконки страниц (у иконок дока размер не задан — они не подходят).
      Finder iconOf(HomeIcon icon) => find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.width != null &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == icon.asset,
          );
      final notesIcon = iconOf(kPage3Icons.first);
      // «Нотатки» — в четвёртой ячейке (верхний ряд, справа).
      expect(tester.getCenter(notesIcon).dx, greaterThan(tester.getCenter(iconOf(safari)).dx + 200));

      await tester.tap(iconOf(safari));
      await tester.pumpAndSettle();
      expect(find.byType(NotesScreen), findsNothing, reason: 'другие иконки заметки не открывают');

      final center = tester.getCenter(notesIcon);
      await tester.tap(notesIcon);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final notes = find.byType(NotesScreen);
      expect(notes, findsOneWidget);
      final route = ModalRoute.of(tester.element(notes))! as IconScaleRoute;
      expect(route.startPosition, center, reason: 'экран вырастает из «Нотаток»');
      await tester.pumpAndSettle();
    });
  });
}
