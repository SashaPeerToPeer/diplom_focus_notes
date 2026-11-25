import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'appearance.dart';
import 'welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.top]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  // Шаблоны должны быть загружены до первого показа, иначе на холодном
  // старте заметки выходят пустыми.
  try {
    await AppSettings().ensureLoaded();
  } catch (e) {
    debugPrint('Не удалось загрузить настройки: $e');
  }
  // Своё оформление (обои, фото, иконки) — тоже до первого кадра.
  try {
    await AppearanceStore.instance.load();
  } catch (e) {
    debugPrint('Не удалось загрузить оформление: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
      ),
      child: const CupertinoTheme(
        data: CupertinoThemeData(
          primaryColor: CupertinoColors.systemBlue,
          scaffoldBackgroundColor: CupertinoColors.systemBackground,
          barBackgroundColor: CupertinoColors.systemBackground,
          textTheme: CupertinoTextThemeData(
            navTitleTextStyle: TextStyle(
              inherit: false,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Color(0xff000000),
            ),
            navLargeTitleTextStyle: TextStyle(
              inherit: false,
              fontSize: 40,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.37,
              color: Color(0xff000000),
            ),
            navActionTextStyle: TextStyle(
              inherit: false,
              fontSize: 17,
              color: CupertinoColors.systemBlue,
            ),
          ),
        ),
        child: CupertinoApp(
          theme: CupertinoThemeData(
            primaryColor: CupertinoColors.systemBlue,
            scaffoldBackgroundColor: CupertinoColors.systemBackground,
          ),
          home: WelcomeScreen(),
        ),
      ),
    );
  }
}
