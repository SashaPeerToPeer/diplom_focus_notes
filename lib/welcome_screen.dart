import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'appearance_screen.dart';
import 'home_screen.dart';
import 'lock_screen.dart';
import 'settings_screen.dart';

/// Стартовый экран фокусника: начать показ, настройки, выход.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CupertinoButton.filled(
                onPressed: () {
                  // Новый показ: забываем цифры, введённые в прошлый раз.
                  first = 0;
                  second = 0;
                  Navigator.of(context).pushReplacement(
                    CupertinoPageRoute(builder: (_) => const LockScreen(next: MyPageView())),
                  );
                },
                child: const Text('Почати показ'),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute(builder: (_) => const SettingsScreen()),
                ),
                child: const Text('Налаштування'),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute(builder: (_) => const AppearanceScreen()),
                ),
                child: const Text('Доп. настройки'),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                onPressed: SystemNavigator.pop,
                child: const Text('Вихід'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
