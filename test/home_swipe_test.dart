import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/home_screen.dart';

Finder _icon(String asset) => find.byWidgetPredicate(
      (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset,
    );

PageController _controller(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!;

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(414, 896);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  first = 0;
  second = 0;
  await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
  await tester.pump();
}

// Индекс 13 первой страницы — цифра 1, индекс 18 второй — цифра 5.
const _page1Digit1 = 'assets/images1/reminders.png'; // индекс 13
const _page1Digit2 = 'assets/images1/clock.png'; // индекс 14
const _page2Digit5 = 'assets/images2/GClassRoom.png'; // индекс 18

void main() {
  testWidgets('свайп влево с иконки листает вперёд и задаёт первую цифру', (tester) async {
    await _pumpHome(tester);

    await tester.timedDrag(_icon(_page1Digit1), const Offset(-300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(_controller(tester).page, 1);
    expect(first, 13);
  });

  testWidgets('свайп вправо со второй страницы листает назад, а не вперёд', (tester) async {
    await _pumpHome(tester);
    await tester.timedDrag(_icon(_page1Digit1), const Offset(-300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(_controller(tester).page, 1);

    await tester.timedDrag(_icon(_page2Digit5), const Offset(300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(_controller(tester).page, 0);
    expect(second, 18, reason: 'свайп с иконки второй страницы перезаписывает вторую цифру');
  });

  testWidgets('за первой страницей нет пустоты', (tester) async {
    await _pumpHome(tester);

    final gesture = await tester.startGesture(tester.getCenter(_icon(_page1Digit1)));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_controller(tester).position.pixels, greaterThanOrEqualTo(0));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_controller(tester).page, 0);
  });

  testWidgets('простое касание иконки цифру не меняет', (tester) async {
    await _pumpHome(tester);
    await tester.timedDrag(_icon(_page1Digit1), const Offset(-300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.timedDrag(_icon(_page2Digit5), const Offset(300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(first, 13);

    // Коснулись другой иконки без свайпа, потом листнули с пустого места.
    await tester.tap(_icon(_page1Digit2));
    await tester.pump();
    await tester.timedDrag(find.byType(PageView), const Offset(-300, 0), const Duration(milliseconds: 300),
        warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(first, 13);
  });

  testWidgets('короткий быстрый рывок с иконки листает, как пальцем на телефоне', (tester) async {
    await _pumpHome(tester);

    // ~30 % ширины экрана, но быстро: страница должна перелистнуться.
    await tester.fling(_icon(_page1Digit1), const Offset(-120, 0), 1500);
    await tester.pumpAndSettle();
    expect(_controller(tester).page, 1);
    expect(first, 13);

    // Такой же рывок вправо со второй страницы — назад.
    await tester.fling(_icon(_page2Digit5), const Offset(120, 0), 1500);
    await tester.pumpAndSettle();
    expect(_controller(tester).page, 0);
    expect(second, 18);
  });

  testWidgets('резкий рывок в пару точек (страница уходит по инерции) записывает цифру', (tester) async {
    await _pumpHome(tester);

    // Первая точка уходит на распознавание свайпа, дальше — почти только
    // инерция. Так выглядит очень быстрый рывок пальцем.
    final gesture = await tester.startGesture(tester.getCenter(_icon(_page1Digit1)));
    await gesture.moveBy(const Offset(-40, 0), timeStamp: const Duration(milliseconds: 8));
    await gesture.moveBy(const Offset(-60, 0), timeStamp: const Duration(milliseconds: 16));
    await gesture.up(timeStamp: const Duration(milliseconds: 20));
    await tester.pumpAndSettle();

    expect(_controller(tester).page, 1);
    expect(first, 13);
  });

  testWidgets('свайп вниз по виджету «Погода» (верхний левый элемент) выходит на приветствие', (tester) async {
    await _pumpHome(tester);

    await tester.timedDrag(find.textContaining('погоде'), const Offset(0, 200), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Почати показ'), findsOneWidget);
  });

  testWidgets('свайп вниз по другой иконке не выходит', (tester) async {
    await _pumpHome(tester);

    await tester.timedDrag(_icon(_page1Digit1), const Offset(0, 200), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Почати показ'), findsNothing);
    expect(find.byType(MyPageView), findsOneWidget);
  });

  testWidgets('свайп с пустого места цифру не меняет', (tester) async {
    await _pumpHome(tester);

    await tester.timedDragFrom(const Offset(207, 700), const Offset(-300, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(_controller(tester).page, 1);
    expect(first, 0);
  });
}
