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
}
