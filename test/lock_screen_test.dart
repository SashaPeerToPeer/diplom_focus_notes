import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/lock_screen.dart';

Widget _app() => const CupertinoApp(
      home: LockScreen(next: Text('NEXT')),
    );

Future<void> _pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
}

void main() {
  // Переполнение вёрстки во Flutter-тесте — это ошибка, тест упадёт сам.
  const sizes = {
    'iPhone SE (375×667)': Size(375, 667),
    'Android 360×800': Size(360, 800),
    'iPhone XR (414×896)': Size(414, 896),
    'iPhone 15 Pro Max (430×932)': Size(430, 932),
    'узкий 320×568': Size(320, 568),
    'окно браузера 1280×720': Size(1280, 720),
  };

  for (final entry in sizes.entries) {
    testWidgets('без переполнения и все кнопки на экране: ${entry.key}', (tester) async {
      await _pumpAt(tester, entry.value);

      final screen = Offset.zero & entry.value;
      for (final digit in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0', 'SOS', 'Отменить']) {
        final rect = tester.getRect(find.text(digit));
        expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight), isTrue,
            reason: '$digit вне экрана: $rect');
      }

      // Ряды кнопок не налезают друг на друга.
      final one = tester.getCenter(find.text('1'));
      final four = tester.getCenter(find.text('4'));
      final zero = tester.getCenter(find.text('0'));
      expect(four.dy - one.dy, greaterThan(0));
      expect(zero.dy, greaterThan(four.dy));
    });
  }

  testWidgets('«Отменить» становится «Удалить» и стирает цифру', (tester) async {
    await _pumpAt(tester, const Size(414, 896));

    expect(find.text('Отменить'), findsOneWidget);
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.text('Удалить'), findsOneWidget);

    await tester.tap(find.text('Удалить'));
    await tester.pump();
    expect(find.text('Отменить'), findsOneWidget);
  });

  testWidgets('«Удалить» тускнеет, пока на него нажимают', (tester) async {
    await _pumpAt(tester, const Size(414, 896));
    await tester.tap(find.text('5'));
    await tester.pump();

    double opacity() => tester
        .widget<AnimatedOpacity>(find.ancestor(of: find.text('Удалить'), matching: find.byType(AnimatedOpacity)))
        .opacity;

    expect(opacity(), 1.0);
    final gesture = await tester.startGesture(tester.getCenter(find.text('Удалить')));
    await tester.pump();
    expect(opacity(), lessThan(1.0));

    await gesture.up();
    await tester.pump();
    // После отпускания цифра стёрта, надпись снова «Отменить» и не тусклая.
    expect(find.text('Отменить'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(find.ancestor(of: find.text('Отменить'), matching: find.byType(AnimatedOpacity))).opacity,
      1.0,
    );
  });

  testWidgets('после 6 цифр открывается следующий экран', (tester) async {
    await _pumpAt(tester, const Size(414, 896));

    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('NEXT'), findsOneWidget);
  });
}
