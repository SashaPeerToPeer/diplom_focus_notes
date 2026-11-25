import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/home_defaults.dart';
import 'package:untitled1/home_screen.dart';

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
    expect(look.isIconChanged(icon), isFalse);
  });

  test('сохранённое переживает перезапуск, сброс возвращает по умолчанию', () async {
    final icon = kPage2Icons[13];
    await AppearanceStore.instance.save(AppearanceData(
      wallpaper: kTestPng,
      photoWidget: kTestPng2,
      iconImages: {icon.id: kTestPng},
      iconLabels: {icon.id: 'Мой банк'},
    ));

    // «Перезапуск»: заново читаем из хранилища.
    await AppearanceStore.instance.load();
    var look = AppearanceStore.instance.value;
    expect((look.wallpaperImage as MemoryImage).bytes, kTestPng);
    expect((look.photoWidgetImage as MemoryImage).bytes, kTestPng2);
    expect(look.iconImage(icon), isA<MemoryImage>());
    expect(look.iconLabel(icon), 'Мой банк');
    expect(look.isIconChanged(icon), isTrue);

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
          iconImages: {faceTime.id: kTestPng2},
          iconLabels: {faceTime.id: 'Видеозвонок'},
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
}
