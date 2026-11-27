import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/appearance.dart';
import 'package:untitled1/home_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppearanceStore.instance.load();
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    for (final size in [const Size(375, 812), const Size(390, 844), const Size(414, 896)]) {
      testWidgets('все ячейки цифр, $kind, $size', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const CupertinoApp(home: MyPageView()));
        await tester.pump();
        final m = HomeMetrics(size, EdgeInsets.zero);
        final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
        final failures = <String>[];
        for (final page in [0, 1]) {
          for (final cell in [13, 14, 15, 17, 18, 19, 21, 22, 23, if (page == 1) 9]) {
            first = 0;
            second = 0;
            controller.jumpToPage(page);
            await tester.pumpAndSettle();
            final center = Offset(m.columnCenter(cell % 4), m.rowTop(cell ~/ 4) + m.iconSize / 2);
            final gesture = await tester.startGesture(center, kind: kind);
            for (var i = 0; i < 10; i++) {
              await gesture.moveBy(Offset(page == 0 ? -25 : 25, 0));
              await tester.pump(const Duration(milliseconds: 16));
            }
            await gesture.up();
            await tester.pumpAndSettle();
            final got = page == 0 ? first : second;
            if (got != cell) failures.add('page $page cell $cell -> $got');
          }
        }
        expect(failures, isEmpty);
      });
    }
  }
}
