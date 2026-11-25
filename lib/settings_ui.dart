import 'package:flutter/cupertino.dart';

/// Общие кусочки экранов настроек оформления.

/// Заголовок раздела, как в настройках iOS: мелкий серый, заглавными.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: CupertinoColors.secondaryLabel,
      ),
    );
  }
}

/// Пояснение под разделом, как в настройках iOS: мелкий серый текст.
class SectionFooter extends StatelessWidget {
  const SectionFooter(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 13, letterSpacing: 0, color: CupertinoColors.secondaryLabel),
    );
  }
}

/// Диалог «Сохранить изменения?» при уходе с экрана.
/// Возвращает `true` — сохранить, `false` — не сохранять, `null` — остаться.
Future<bool?> askSaveChanges(BuildContext context, {String text = 'Вы изменили оформление, но не сохранили его.'}) {
  return showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('Сохранить изменения?'),
      content: Text(text),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Сохранить'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Не сохранять'),
        ),
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Отмена'),
        ),
      ],
    ),
  );
}

/// Простое сообщение с кнопкой «OK».
Future<void> showMessage(BuildContext context, String title, [String? text]) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: text == null ? null : Text(text),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
      ],
    ),
  );
}

/// Кнопка «Сохранить» в навигационной панели: неактивна, пока нечего
/// сохранять; после сохранения коротко показывает «Сохранено».
class SaveNavButton extends StatelessWidget {
  const SaveNavButton({super.key, required this.dirty, required this.justSaved, required this.onSave});

  final bool dirty;
  final bool justSaved;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    if (justSaved && !dirty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4),
        child: Text('Сохранено ✓', style: TextStyle(color: CupertinoColors.systemGreen, fontSize: 16)),
      );
    }
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: dirty ? onSave : null,
      child: const Text('Сохранить', style: TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}

/// Две кнопки под превью: «Выбрать фото» и «Сбросить».
class PickResetButtons extends StatelessWidget {
  const PickResetButtons({
    super.key,
    required this.pickLabel,
    required this.onPick,
    required this.onReset,
  });

  final String pickLabel;
  final VoidCallback onPick;

  /// `null` — сбрасывать нечего (кнопка неактивна).
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: CupertinoButton.filled(
            padding: const EdgeInsets.symmetric(vertical: 12),
            onPressed: onPick,
            child: Text(pickLabel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 12),
            color: CupertinoColors.systemGrey5,
            onPressed: onReset,
            child: Text(
              'Сбросить',
              style: TextStyle(
                color: onReset == null ? CupertinoColors.inactiveGray : CupertinoColors.destructiveRed,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Подпись-состояние под превью: «Стандартные обои» / «Своё фото».
class StateCaption extends StatelessWidget {
  const StateCaption({super.key, required this.custom, required this.defaultText, required this.customText});

  final bool custom;
  final String defaultText;
  final String customText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          custom ? CupertinoIcons.photo_fill : CupertinoIcons.checkmark_seal,
          size: 16,
          color: custom ? CupertinoColors.activeBlue : CupertinoColors.secondaryLabel,
        ),
        const SizedBox(width: 6),
        Text(
          custom ? customText : defaultText,
          style: TextStyle(
            fontSize: 14,
            color: custom ? CupertinoColors.activeBlue : CupertinoColors.secondaryLabel,
          ),
        ),
      ],
    );
  }
}
