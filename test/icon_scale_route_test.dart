import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/icon_scale_route.dart';

/// Экран, который считает, сколько раз его создали.
class _Probe extends StatefulWidget {
  const _Probe();

  static int inits = 0;
  static EdgeInsets? lastPadding;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    _Probe.inits++;
  }

  @override
  Widget build(BuildContext context) {
    _Probe.lastPadding = MediaQuery.paddingOf(context);
    return const ColoredBox(color: Color(0xFFFFFFFF), child: Center(child: Text('PROBE')));
  }
}

void main() {
  group('кривая открытия совпадает с покадровыми замерами видео', () {
    const curve = IconScaleRoute.openCurve;
    // Кадры 30 к/с при длительности 0,55 с; доля пути по ширине карточки.
    const measured = {1: 0.145, 2: 0.32, 3: 0.515, 4: 0.65, 5: 0.77, 6: 0.85, 7: 0.93};

    test('начало и конец', () {
      expect(curve.transform(0), 0);
      expect(curve.transform(1), 1);
    });

    test('каждый кадр в пределах ±0,07 от видео', () {
      measured.forEach((frame, p) {
        final t = (frame / 29.19) / 0.55;
        expect(curve.transform(t), closeTo(p, 0.07), reason: 'кадр $frame');
      });
    });

    test('монотонно растёт без отскока', () {
      var prev = 0.0;
      for (var i = 1; i <= 100; i++) {
        final v = curve.transform(i / 100);
        expect(v, greaterThanOrEqualTo(prev));
        expect(v, lessThanOrEqualTo(1.0));
        prev = v;
      }
    });
  });

  testWidgets('экран не пересоздаётся, по окончании во весь экран и с отступом сверху', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47);
    addTearDown(tester.view.reset);
    _Probe.inits = 0;

    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(CupertinoApp(navigatorKey: navKey, home: const SizedBox()));

    navKey.currentState!.push(IconScaleRoute(
      child: const _Probe(),
      startPosition: const Offset(60, 100),
      startSize: 60,
      iconImage: const AssetImage('assets/images3/notes.png'),
    ));

    // Проходим открытие кадр за кадром.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 34));
    }
    await tester.pumpAndSettle();

    expect(_Probe.inits, 1, reason: 'экран создан один раз за всю анимацию');
    expect(tester.getRect(find.byType(_Probe)), const Rect.fromLTWH(0, 0, 390, 844));
    expect(_Probe.lastPadding?.top, 47, reason: 'отступ под строку состояния сохранён');

    // Закрытие: до конца анимации экран тоже не пересоздаётся.
    navKey.currentState!.pop();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_Probe.inits, 1);
    await tester.pumpAndSettle();
    expect(find.text('PROBE'), findsNothing);
  });
}
