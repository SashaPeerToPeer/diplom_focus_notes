import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/main.dart';
import 'package:untitled1/welcome_screen.dart';

void main() {
  testWidgets('списки во всём приложении тянутся и мышью (для проверки в браузере)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pump();
    final devices = ScrollConfiguration.of(tester.element(find.byType(WelcomeScreen))).dragDevices;
    expect(devices, containsAll([PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad]));
  });
}
