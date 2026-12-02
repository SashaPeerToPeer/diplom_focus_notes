// Инструмент, не тест (в обычный `flutter test` не входит — имя без _test).
// Рендерит экраны «Заметок» в PNG шрифтом Roboto (как на Android и в
// браузере) при 390×844 и строке состояния 47 pt — для сверки с кадрами
// видео iPhone. Запуск:
//   flutter test test/render/notes_render.dart
// Картинки — в build/render (или в папку из RENDER_OUT). Шрифты ищутся
// сами: Roboto — в кэше Flutter SDK, CupertinoIcons — по
// .dart_tool/package_config.json; при нужде пути задаются через
// FLUTTER_FONTS и CUP_ICONS.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/notes_screen.dart';

final out = Platform.environment['RENDER_OUT'] ?? 'build/render';

/// Папка material_fonts в кэше SDK: тест запускается flutter_tester из
/// `<flutter>/bin/cache/artifacts/engine/...`, от него и поднимаемся.
String _robotoDir() {
  final env = Platform.environment['FLUTTER_FONTS'];
  if (env != null) return env;
  final exe = Platform.resolvedExecutable.replaceAll('\\', '/');
  final i = exe.indexOf('/bin/cache/');
  if (i < 0) throw StateError('Не найден кэш Flutter SDK; задайте FLUTTER_FONTS');
  return '${exe.substring(0, i)}/bin/cache/artifacts/material_fonts';
}

/// CupertinoIcons.ttf из пакета cupertino_icons (по package_config.json).
String _cupertinoIconsFont() {
  final env = Platform.environment['CUP_ICONS'];
  if (env != null) return env;
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final pkg = (config['packages'] as List).cast<Map<String, dynamic>>().firstWhere((p) => p['name'] == 'cupertino_icons');
  final root = Uri.parse(pkg['rootUri'] as String);
  final dir = root.isAbsolute ? root.toFilePath() : Directory('.dart_tool').uri.resolveUri(root).toFilePath();
  return '$dir/assets/CupertinoIcons.ttf';
}

Future<void> loadFonts() async {
  final fonts = _robotoDir();
  final roboto = FontLoader('Roboto');
  for (final f in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf']) {
    roboto.addFont(Future.value(ByteData.sublistView(File('$fonts/$f').readAsBytesSync())));
  }
  await roboto.load();
  final icons = FontLoader('packages/cupertino_icons/CupertinoIcons');
  icons.addFont(Future.value(ByteData.sublistView(File(_cupertinoIconsFont()).readAsBytesSync())));
  await icons.load();
}

Future<void> shot(WidgetTester tester, String name) async {
  final ro = tester.binding.renderViews.first.debugLayer!;
  final img = await tester.runAsync(() async {
    final scene = (ro as OffsetLayer).toImage(const Offset(0, 0) & const Size(390, 844), pixelRatio: 2);
    final i = await scene;
    return (await i.toByteData(format: ui.ImageByteFormat.png))!;
  });
  Directory(out).createSync(recursive: true);
  File('$out/$name.png').writeAsBytesSync(img!.buffer.asUint8List());
}

void main() {
  testWidgets('render', (tester) async {
    await tester.runAsync(loadFonts);
    SharedPreferences.setMockInitialValues({
      'template_entries_v1': jsonEncode([
        SettingsTemplate('x', '100 продуктов', ['Пиво', 'Водка', 'sim 24', '150'], selected: true).toJson(),
        SettingsTemplate('y', 'Gali’s park', ['фото'], selected: true).toJson(),
      ]),
    });
    await AppSettings().loadSettings();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    await tester.pumpWidget(CupertinoApp(
      theme: const CupertinoThemeData(textTheme: CupertinoTextThemeData(textStyle: TextStyle(fontFamily: 'Roboto'))),
      builder: (context, child) => DefaultTextStyle(style: const TextStyle(fontFamily: 'Roboto'), child: child!),
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (context, a, b) => const NotesScreen(myList: [
          ['Пиво', 'Водка', 'sim 24', '150'],
          ['фото'],
        ]),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    await shot(tester, 'list');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await shot(tester, 'list_scrolled');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(390 - 15 - 22, 47 + 22));
    await tester.pumpAndSettle();
    await shot(tester, 'menu');
    await tester.tapAt(const Offset(40, 700));
    await tester.pumpAndSettle();
    await tester.tap(find.text('100 продуктов'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'open_mid');
    // Конец перехода: страница почти на месте — углы не должны быть чёрными.
    await tester.pump(const Duration(milliseconds: 230));
    await shot(tester, 'open_end');
    await tester.pumpAndSettle();
    await shot(tester, 'detail');
    // Закрытие кнопкой «назад»: середина и конец.
    await tester.tapAt(const Offset(37, 47 + 22));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 190));
    await shot(tester, 'back_mid');
    await tester.pump(const Duration(milliseconds: 150));
    await shot(tester, 'back_end');
    await tester.pumpAndSettle();
    await tester.tap(find.text('100 продуктов'));
    await tester.pumpAndSettle();
    await tester.drag(find.textContaining('1.Пиво'), const Offset(0, 100));
    await tester.pumpAndSettle();
    await shot(tester, 'detail_date');
    await tester.tapAt(const Offset(37, 47 + 22));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(390 - 27 - 24, 844 - 28 - 24));
    await tester.pumpAndSettle();
    await shot(tester, 'editor');
  });
}
