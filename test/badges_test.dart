import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/home_defaults.dart';
import 'package:untitled1/home_screen.dart';
import 'package:untitled1/icons_editor_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppearanceStore.instance.load();
  });

  test('число на бейдже: до 10 000 слитно, дальше — с пробелом', () {
    expect(formatBadge(1), '1');
    expect(formatBadge(882), '882');
    expect(formatBadge(1861), '1861');
    expect(formatBadge(9999), '9999');
    expect(formatBadge(10000), '10 000');
    expect(formatBadge(10853), '10 853');
    expect(formatBadge(36469), '36 469');
    expect(formatBadge(1234567), '1 234 567');
  });

  test('стандартные бейджи: Telegram 882, Почта 10 853, Сообщения в доке 500; у «Нотаток» нет', () async {
    final look = AppearanceStore.instance.value;
    expect(look.badgeFor(kIconById['p2_telegram']!), 882);
    expect(look.badgeFor(kIconById['p1_mail']!), 10853);
    expect(look.badgeFor(kIconById['dock_messages']!), 500);
    expect(look.badgeFor(kPage1Icons[0]), isNull);
    expect(look.copyWith(badges: {kNotesIconId: 5}).badgeFor(kPage3Icons.first), isNull);
  });

  test('сохраняются, переживают перезапуск; «убрать все» не возвращает стандартные', () async {
    await AppearanceStore.instance.save(AppearanceData.empty.copyWith(badges: {'p1_facetime': 3}));
    await AppearanceStore.instance.load();
    expect(AppearanceStore.instance.value.effectiveBadges, {'p1_facetime': 3});

    await AppearanceStore.instance.save(AppearanceData.empty.copyWith(badges: <String, int>{}));
    await AppearanceStore.instance.load();
    expect(AppearanceStore.instance.value.effectiveBadges, isEmpty);

    await AppearanceStore.instance.save(AppearanceData.empty.copyWith(badges: Map.of(kDefaultBadges)));
    expect(AppearanceStore.instance.value.badges, isNull, reason: 'как стандартные — не хранится');
  });

  testWidgets('на главном экране бейдж у правого верхнего угла иконки, как на iPhone 14', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
    await tester.pump();

    final m = HomeMetrics(const Size(390, 844), EdgeInsets.zero);
    final mail = tester.getRect(find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == kIconById['p1_mail']!.asset));
    final badge = tester.getRect(find.byKey(const ValueKey('badge-10853')));
    expect(find.text('10 853'), findsOneWidget);
    expect(badge.height, closeTo(25.08, 0.05));
    expect(badge.right - mail.right, closeTo(10.8, 0.1));
    expect(mail.top - badge.top, closeTo(10.8, 0.1));
    expect(badge.width, greaterThan(badge.height), reason: 'длинное число — капсула');
    expect(m.badgeHeight, closeTo(25.08, 0.01));

    // Сообщения в доке.
    expect(find.text('500'), findsOneWidget);
  });

  testWidgets('в редакторе: бейдж добавить и убрать; у «Нотаток» пункта нет', (tester) async {
    tester.view.physicalSize = const Size(414, 896);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CupertinoApp(home: IconsEditorScreen()));
    await tester.pumpAndSettle();

    Future<void> openTile(String key) async {
      final tile = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(tile, 150, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    // FaceTime: добавить 7.
    await openTile('icon-tile-p1_facetime');
    await tester.tap(find.text('Добавить бейдж'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('badge-field')), '7');
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(find.text('бейдж 7'), findsOneWidget);

    // Почта: убрать.
    await openTile('icon-tile-p1_mail');
    await tester.tap(find.text('Бейдж: 10 853'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Убрать'));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Сохранить'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(AppearanceStore.instance.value.effectiveBadges,
        {'p2_telegram': 882, 'dock_messages': 500, 'p3_ubereats': 1, 'p1_facetime': 7});

    // «Нотатки».
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Экран 3'));
    await tester.pumpAndSettle();
    await openTile('icon-tile-p3-0');
    expect(find.text('Добавить бейдж'), findsNothing);
  });
}
