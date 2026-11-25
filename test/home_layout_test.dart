import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/home_screen.dart';

Finder _icon(String asset) => find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset,
    );

/// (размер экрана, строка состояния сверху)
const _screens = {
  'iPhone SE (375×667)': (Size(375, 667), 20.0),
  'маленький 320×568': (Size(320, 568), 20.0),
  'Android 360×800': (Size(360, 800), 24.0),
  'iPhone 14 (390×844)': (Size(390, 844), 47.0),
  'iPhone XR (414×896)': (Size(414, 896), 44.0),
  'iPhone 15 Pro Max (430×932)': (Size(430, 932), 59.0),
  'окно браузера 1280×720': (Size(1280, 720), 0.0),
};

Future<void> _pump(WidgetTester tester, Size size, double top) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: top);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
  await tester.pump();
}

void main() {
  test('эталон iPhone 14 (390×844): как на снимках экрана', () {
    final m = HomeMetrics(const Size(390, 844), const EdgeInsets.only(top: 47));
    expect(m.iconSize, closeTo(63.35, 0.05));
    expect(m.labelSize, closeTo(13 * HomeMetrics.labelFontFactor, 0.01));
    expect(m.columnCenter(0), closeTo(59.7, 0.5)); // на снимке сетка сдвинута на полпикселя
    expect(m.columnCenter(3), closeTo(329.6, 0.5));
    expect(m.rowPitch, closeTo(97.66, 0.05));
    expect(m.rowTop(2), closeTo(264.0, 0.5), reason: 'FaceTime — третий ряд');
    // Виджет 161×161, слева 24,4, сверху 67,3.
    expect(m.widgetSize, closeTo(161.0, 0.1));
    expect(m.widgetCenterX(0) - m.widgetSize / 2, closeTo(24.4, 0.3));
    expect(m.rowTop(0) - m.widgetLift, closeTo(67.3, 0.3));
    // Док: 12,5 по бокам и снизу, высота 95,7.
    expect(m.dockSide, closeTo(12.5, 0.05));
    expect(m.dockBottom, closeTo(12.5, 0.05));
    expect(m.dockHeight, closeTo(95.7, 0.1));
  });

  test('iPhone XR (414×896) — как на видео: иконка 63,6, ряды 104, виджет 168', () {
    final m = HomeMetrics(const Size(414, 896), const EdgeInsets.only(top: 48));
    expect(m.iconSize, closeTo(63.6, 0.1));
    expect(m.labelSize, closeTo(13 * HomeMetrics.labelFontFactor, 0.1));
    expect(m.columnCenter(1) - m.columnCenter(0), closeTo(95.3, 0.3));
    expect(m.rowPitch, closeTo(104, 0.5));
    expect(m.widgetSize, closeTo(168, 1));
    expect(m.rowTop(0), closeTo(71.3, 0.5));
  });

  for (final entry in _screens.entries) {
    final (size, top) = entry.value;
    testWidgets('всё на месте: ${entry.key}', (tester) async {
      await _pump(tester, size, top);
      final m = HomeMetrics(size, EdgeInsets.only(top: top));
      final screen = Offset.zero & size;

      // Все иконки первой страницы на экране, ниже строки состояния, одного размера.
      final images = tester.widgetList<Image>(find.byWidgetPredicate((w) =>
          w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains('images1/')));
      expect(images.length, 16);
      for (final img in images) {
        final r = tester.getRect(find.byWidget(img));
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue, reason: '$r вне экрана');
        expect(r.top, greaterThanOrEqualTo(top), reason: 'иконка под строкой состояния');
        expect(r.width, closeTo(m.iconSize, 0.01));
      }

      // Виджеты: квадратные, на экране, их подписи не налезают на ряд иконок.
      final photo = tester.getRect(_icon('assets/widgets/photo_widget.jpg'));
      expect(screen.contains(photo.topLeft) && screen.contains(photo.bottomRight), isTrue);
      expect(photo.width, closeTo(photo.height, 0.01));
      expect(photo.top, greaterThanOrEqualTo(top));
      expect(tester.getRect(find.text('Погода')).bottom, lessThan(m.rowTop(2)), reason: 'подпись виджета налезает на иконки');
      expect(find.textContaining('погоде'), findsOneWidget);

      // Подписи не налезают на следующий ряд, последний ряд — выше дока.
      final firstLabel = tester.getRect(find.text('FaceTime'));
      expect(firstLabel.bottom, lessThan(m.rowTop(3)), reason: 'подпись налезает на ряд ниже');
      final lastLabel = tester.getRect(find.text('Health'));
      expect(lastLabel.bottom, lessThan(m.dockTop), reason: 'последний ряд заходит на док');

      // Длинная подпись обрезается в пределах своей колонки.
      final long = tester.getRect(find.text('Налаштування'));
      expect(long.width, lessThanOrEqualTo(m.labelWidth + 0.01));

      // Иконки дока под колонками сетки.
      final dockPhone = tester.getRect(_icon('assets/lowbarimages/phone.png'));
      final faceTime = tester.getRect(_icon('assets/images1/facetime.png'));
      expect(dockPhone.center.dx, closeTo(faceTime.center.dx, 0.5));
      expect(dockPhone.top, greaterThan(m.dockTop));
    });
  }

  testWidgets('тап по виджету и иконке «Фото» ничего не открывает (галерея — заглушка)', (tester) async {
    await _pump(tester, const Size(414, 896), 44);

    await tester.tap(_icon('assets/widgets/photo_widget.jpg'));
    await tester.pumpAndSettle();
    await tester.tap(_icon('assets/images1/photo.png'));
    await tester.pumpAndSettle();

    expect(find.text('Медиатека'), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);
  });

  testWidgets('в широком окне иконки не раздуваются', (tester) async {
    await _pump(tester, const Size(1280, 720), 0);
    final r = tester.getRect(_icon('assets/images1/facetime.png'));
    expect(r.width, lessThan(70));
  });
}
