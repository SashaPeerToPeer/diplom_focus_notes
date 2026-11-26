import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/home_defaults.dart';
import 'package:untitled1/home_folder.dart';
import 'package:untitled1/home_screen.dart';
import 'package:untitled1/icons_editor_screen.dart';

HomeIcon get _taxi => AppearanceStore.instance.value.iconFor(kTaxiFolderId)!;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppearanceStore.instance.load();
  });

  group('хранилище', () {
    test('по умолчанию: «Нотатки» и папка «Такси» с Bond, Uber, Uber Eats; бейдж папки — сумма', () {
      final look = AppearanceStore.instance.value;
      expect([for (final i in look.page3Icons) i.id], [kNotesIconId, kTaxiFolderId]);
      expect(look.isFolder(_taxi), isTrue);
      expect(look.iconLabel(_taxi), 'Такси');
      expect([for (final i in look.folderIcons(_taxi)) i.label], ['Bond', 'Uber', 'Uber Eats']);
      expect(look.badgeFor(_taxi), 1, reason: 'Uber Eats 1');
      final more = look.copyWith(badges: {...kDefaultBadges, 'p3_bond': 4});
      expect(more.badgeFor(_taxi), 5);
    });

    test('иконки в папке стоят на её экране: не свободны, повтор считается', () {
      final look = AppearanceStore.instance.value;
      expect(look.whereIcons()['p3_uber'], ['Экран 3']);
      expect(look.freeIcons.any((i) => i.id == 'p3_uber'), isFalse);
      final dup = look.copyWith(slots: {kPage1Icons[0].id: 'p3_uber'});
      expect(dup.duplicates().keys.single.id, 'p3_uber');
    });

    test('папка, которая нигде не стоит, удаляется при сохранении; её иконки свободны', () {
      final look = AppearanceStore.instance.value.copyWith(page3: [kNotesIconId]);
      expect(look.freeIcons.map((i) => i.id), containsAll(['p3_bond', 'p3_uber', 'p3_ubereats']));
      expect(look.withoutUnplacedFolders().effectiveFolders, isEmpty);
    });

    test('сохраняется; папку нельзя поставить в док', () async {
      await AppearanceStore.instance.save(AppearanceData.empty.copyWith(
        folders: {
          'f_x': (name: 'Банки', icons: ['p2_monobank', 'p2_privat24']),
        },
        slots: {kPage1Icons[0].id: 'f_x'},
        page3: [kNotesIconId],
      ));
      SharedPreferences.setMockInitialValues({
        ...{
          for (final k in (await SharedPreferences.getInstance()).getKeys())
            k: (await SharedPreferences.getInstance()).get(k)!,
        },
        'appearance_slots': '{"${kPage1Icons[0].id}":"f_x","${kDockIcons[0].id}":"f_x"}',
      });
      await AppearanceStore.instance.load();
      final look = AppearanceStore.instance.value;
      expect(look.placed(kPage1Icons[0]).id, 'f_x');
      expect(look.placed(kDockIcons[0]).id, kDockIcons[0].id, reason: 'в доке папок нет');
      expect([for (final i in look.folderIcons(look.iconFor('f_x')!)) i.id], ['p2_monobank', 'p2_privat24']);
    });
  });

  group('главный экран', () {
    Future<void> toPage3(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
      await tester.pump();
      tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(2);
      await tester.pumpAndSettle();
    }

    testWidgets('папка «Такси» рядом с «Нотатками»: значок, подпись, бейдж 1', (tester) async {
      await toPage3(tester);
      expect(find.byType(FolderIcon), findsOneWidget);
      expect(find.text('Такси'), findsOneWidget);
      expect(find.byKey(const ValueKey('badge-1')), findsOneWidget);
      final folder = tester.getRect(find.byType(FolderIcon));
      final m = HomeMetrics(const Size(390, 844), EdgeInsets.zero);
      expect(folder.width, closeTo(m.iconSize, 0.01));
      expect(folder.center.dx, closeTo(m.columnCenter(1), 0.5), reason: 'вторая ячейка, после «Нотаток»');
    });

    testWidgets('нажатие открывает папку: название, иконки с подписями и бейджем; мимо — закрывается', (tester) async {
      await toPage3(tester);
      await tester.tap(find.byType(FolderIcon));
      await tester.pumpAndSettle();

      expect(find.text('Такси'), findsNWidgets(2), reason: 'подпись на экране и название над панелью');
      for (final name in ['Bond', 'Uber', 'Uber Eats']) {
        expect(find.text(name), findsOneWidget);
      }
      final item = tester.getRect(find.byKey(const ValueKey('folder-item-p3_bond')));
      expect(item.center.dx, lessThan(195), reason: 'первая колонка слева');

      await tester.tapAt(const Offset(195, 800));
      await tester.pumpAndSettle();
      expect(find.text('Bond'), findsNothing);
    });
  });

  group('редактор', () {
    Future<void> pumpEditor(WidgetTester tester) async {
      tester.view.physicalSize = const Size(414, 896);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const CupertinoApp(home: IconsEditorScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Экран 3'));
      await tester.pumpAndSettle();
    }

    Future<void> tapTile(WidgetTester tester, String key) async {
      final tile = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(tile, 150, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester) async {
      final nav = find.byType(Navigator).first;
      tester.state<NavigatorState>(nav).popUntil((r) => r.isFirst);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Сохранить'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('папка в списке; экран папки: переименовать, убрать иконку, добавить другую', (tester) async {
      await pumpEditor(tester);
      expect(find.text('папка · 3 иконки · бейдж 1'), findsOneWidget);
      await tapTile(tester, 'icon-tile-p3-1');
      expect(find.text('ИКОНКИ В ПАПКЕ · 3 ИЗ 9'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('folder-name')), 'Поездки');
      await tester.tap(find.byKey(const ValueKey('folder-remove-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('folder-add')));
      await tester.pumpAndSettle();
      expect(find.text('Добавить в папку'), findsOneWidget);
      // Bond только что убрали — он среди свободных.
      await tester.tap(find.byKey(const ValueKey('free-icon-p3_bond')));
      await tester.pumpAndSettle();
      await save(tester);

      final look = AppearanceStore.instance.value;
      final folder = look.effectiveFolders[kTaxiFolderId]!;
      expect(folder.name, 'Поездки');
      expect(folder.icons, ['p3_uber', 'p3_ubereats', 'p3_bond']);
    });

    testWidgets('удалить папку — уходит с экрана, иконки свободны', (tester) async {
      await pumpEditor(tester);
      await tapTile(tester, 'icon-tile-p3-1');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('folder-delete')), 150,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.byKey(const ValueKey('folder-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      await save(tester);
      final look = AppearanceStore.instance.value;
      expect(look.page3, [kNotesIconId]);
      expect(look.effectiveFolders, isEmpty);
      expect(look.freeIcons.map((i) => i.id), contains('p3_uber'));
    });

    testWidgets('«+» → «Новая папка» → название → иконка внутрь', (tester) async {
      await pumpEditor(tester);
      await tester.tap(find.byKey(const ValueKey('preview-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('new-folder')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('icon-label-field')), 'Соцсети');
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(find.text('ИКОНКИ В ПАПКЕ · 0 ИЗ 9'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('folder-add')));
      await tester.pumpAndSettle();
      final pickerList = find
          .ancestor(of: find.byKey(const ValueKey('std-icon-p1_facetime')), matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(find.byKey(const ValueKey('std-icon-dock_camera')), 150, scrollable: pickerList);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('std-icon-dock_camera')));
      await tester.pumpAndSettle();
      await save(tester);

      final look = AppearanceStore.instance.value;
      final ids = [for (final i in look.page3Icons) i.id];
      expect(ids.length, 3);
      final folder = look.effectiveFolders[ids.last]!;
      expect(folder.name, 'Соцсети');
      expect(folder.icons, ['dock_camera']);
    });
  });

  group('Liquid Glass', () {
    test('закрытие — интервалы §7.2a (линейно 200 мс, кривые внутри интервалов)', () {
      ({double contentP, double glassP, double glass, double bg, double title}) at(int ms) =>
          folderCloseFrameForTest(ms / 1000);
      // Иконки 20–110 мс, стекло 25–120 мс, гаснет 105–140, заголовок 30–130, фон 70–170.
      expect(at(20).contentP, 1);
      expect(at(110).contentP, 0);
      expect(at(25).glassP, 1);
      expect(at(120).glassP, 0);
      expect(at(105).glass, 1);
      expect(at(140).glass, 0);
      expect(at(30).title, 1);
      expect(at(130).title, 0);
      expect(at(70).bg, 1);
      expect(at(170).bg, 0);
      // Контрольные точки (по формулам спецификации).
      expect(at(33).contentP, closeTo(0.97, 0.01));
      expect(at(67).contentP, closeTo(0.53, 0.01));
      expect(at(67).glassP, closeTo(0.66, 0.01));
      expect(at(100).bg, closeTo(0.80, 0.01));
      expect(at(133).bg, closeTo(0.29, 0.01));
    });

    test('геометрия: 390×844 — снятый класс, остальные — приблизительно', () {
      expect(HomeMetrics(const Size(390, 844), EdgeInsets.zero).measured, isTrue);
      expect(HomeMetrics(const Size(414, 896), EdgeInsets.zero).measured, isFalse);
      final m = HomeMetrics(const Size(390, 844), EdgeInsets.zero);
      expect(m.folderPanelSize, const Size(296.67, 346));
      expect(m.folderFirstIcon, const Offset(26.33, 26));
    });

    test('преломление значка: на кромке сдвиг S, глубже зоны D — ноль', () {
      const size = Size(63.33, 63.33);
      final shifts = refractionShiftsForTest(size, 14.25 * 0.8, 26, 15);
      final edgeMid = shifts.firstWhere((p) => p.at.dx == 0 && (p.at.dy - size.height / 2).abs() < 0.01);
      expect(edgeMid.shift, closeTo(26, 0.01));
      final center = shifts.firstWhere((p) => (p.at - size.center(Offset.zero)).distance < 0.01);
      expect(center.shift, 0);
      // На глубине половины зоны — четверть сдвига: S·(1 − 0,5)².
      final half = shifts.where((p) => (p.at.dy - size.height / 2).abs() < 0.01 && p.at.dx > 0 && p.at.dx < 15);
      for (final p in half) {
        expect(p.shift, closeTo(26 * (1 - p.at.dx / 15) * (1 - p.at.dx / 15), 0.05));
      }
    });
  });
}
