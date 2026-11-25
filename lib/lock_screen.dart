import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';

/// Экран «Введите код-пароль», как в iOS до 18-й версии.
///
/// Размеры сняты со скриншота iPhone шириной 414 pt (высота 896 pt)
/// и пересчитываются под текущий экран (см. [_LockMetrics]).
/// После ввода 6 цифр делает pushReplacement на [next].
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.next});

  final Widget next;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  static const int _pinLength = 6;

  static const List<List<String>> _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
  ];

  /// Буквы под цифрами: кириллица и латиница, как на русской раскладке iOS.
  static const Map<String, (String, String)> _letters = {
    '2': ('АБВГ', 'ABC'),
    '3': ('ДЕЖЗ', 'DEF'),
    '4': ('ИЙКЛ', 'GHI'),
    '5': ('МНОП', 'JKL'),
    '6': ('РСТУ', 'MNO'),
    '7': ('ФХЦЧ', 'PQRS'),
    '8': ('ШЩЪЫ', 'TUV'),
    '9': ('ЬЭЮЯ', 'WXYZ'),
  };

  String _pin = '';

  void _onDigit(String digit) {
    if (_pin.length >= _pinLength) return;
    setState(() => _pin += digit);

    if (_pin.length == _pinLength) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          CupertinoPageRoute(builder: (_) => widget.next),
        );
      });
    }
  }

  /// «Отменить», пока ничего не введено, и «Удалить» после первой цифры.
  void _onCancelOrDelete() {
    HapticFeedback.selectionClick();
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final m = _LockMetrics(MediaQuery.sizeOf(context));

    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFFFFFFFF), letterSpacing: 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Те же обои, что на главном экране (свои — из «Доп. настройки»).
            Image(image: AppearanceStore.instance.value.wallpaperImage, fit: BoxFit.cover),
            BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: const ColoredBox(color: Color(0x59000000)),
            ),

            _CenteredAt(
              y: m.y(68),
              child: Icon(CupertinoIcons.lock_fill, size: m.s(22), color: const Color(0xFFFFFFFF)),
            ),
            _CenteredAt(
              y: m.y(153),
              child: Text(
                'Введите код-пароль',
                style: TextStyle(fontSize: m.s(22), fontWeight: FontWeight.w400),
              ),
            ),
            _CenteredAt(
              y: m.y(191),
              child: Text(
                'Для активации Face ID\nвведите код-пароль',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: m.s(15), height: 1.3, fontWeight: FontWeight.w400),
              ),
            ),
            _CenteredAt(
              y: m.y(238),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _pinLength; i++)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: (m.s(39.2) - m.s(13.3)) / 2),
                      child: _PinDot(filled: i < _pin.length, size: m.s(13.3), border: m.s(1.1)),
                    ),
                ],
              ),
            ),

            for (var r = 0; r < _rows.length; r++)
              for (var c = 0; c < 3; c++)
                _keyAt(m, row: r, col: c, digit: _rows[r][c]),
            _keyAt(m, row: 3, col: 1, digit: '0'),

            _bottomLabel(m, col: 0, text: 'SOS', onTap: HapticFeedback.selectionClick),
            _bottomLabel(
              m,
              col: 2,
              text: _pin.isEmpty ? 'Отменить' : 'Удалить',
              onTap: _onCancelOrDelete,
            ),
          ],
        ),
      ),
    );
  }

  Widget _keyAt(_LockMetrics m, {required int row, required int col, required String digit}) {
    final d = m.keySize;
    return Positioned(
      left: m.colX(col) - d / 2,
      top: m.rowY(row) - d / 2,
      width: d,
      height: d,
      child: _KeyButton(
        digit: digit,
        letters: _letters[digit],
        // У «1» букв нет, но цифра стоит на той же высоте, что и у соседей.
        // «0» в iOS стоит по центру круга.
        raised: digit != '0',
        k: m.k,
        onTap: () => _onDigit(digit),
      ),
    );
  }

  Widget _bottomLabel(_LockMetrics m, {required int col, required String text, required VoidCallback onTap}) {
    final width = m.s(130);
    return Positioned(
      left: m.colX(col) - width / 2,
      width: width,
      top: m.bottomLabelY,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: _PressableLabel(
          text: text,
          fontSize: m.s(17.5),
          verticalPadding: m.s(10),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Текстовая кнопка внизу («SOS», «Отменить», «Удалить»).
/// Как в iOS: при нажатии текст сразу тускнеет и плавно возвращается.
class _PressableLabel extends StatefulWidget {
  const _PressableLabel({
    required this.text,
    required this.fontSize,
    required this.verticalPadding,
    required this.onTap,
  });

  final String text;
  final double fontSize;
  final double verticalPadding;
  final VoidCallback onTap;

  @override
  State<_PressableLabel> createState() => _PressableLabelState();
}

class _PressableLabelState extends State<_PressableLabel> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedOpacity(
        duration: Duration(milliseconds: _pressed ? 0 : 280),
        opacity: _pressed ? 0.35 : 1.0,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.verticalPadding),
          child: Text(
            widget.text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: widget.fontSize, fontWeight: FontWeight.w400),
          ),
        ),
      ),
    );
  }
}

/// Пересчёт размеров эталонного экрана 414×896 pt под текущий.
///
/// Вертикальные позиции растягиваются по высоте экрана ([y]), а размеры
/// элементов масштабируются коэффициентом [k] ([s]): по ширине, но не
/// сильно больше, чем позволяет высота. Шаг рядов кнопок не меньше
/// размера кнопки, поэтому на низких экранах они не налезают друг на друга.
class _LockMetrics {
  _LockMetrics(Size size)
      : width = size.width,
        height = size.height,
        sy = size.height / 896,
        k = math.min(size.width / 414, size.height / 896 * 1.15);

  final double width;
  final double height;
  final double sy;
  final double k;

  double y(double ref) => ref * sy;
  double s(double ref) => ref * k;

  double get keySize => s(81);
  double colX(int col) => width / 2 + (col - 1) * s(108);
  double get _rowPitch => math.max(y(101.6), keySize * 1.08);
  double rowY(int row) => y(352) + row * _rowPitch;

  /// Центр строки «SOS / Отменить»: 63 pt от низа на эталоне,
  /// но не выше, чем под последним рядом кнопок.
  double get bottomLabelY => math.max(height - y(63), rowY(3) + keySize / 2 + s(28));
}

/// Кладёт [child] так, чтобы его центр был на высоте [y], по центру по ширине.
class _CenteredAt extends StatelessWidget {
  const _CenteredAt({required this.y, required this.child});

  final double y;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: y,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: Center(child: child),
      ),
    );
  }
}

class _PinDot extends StatelessWidget {
  const _PinDot({required this.filled, required this.size, required this.border});

  final bool filled;
  final double size;
  final double border;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? const Color(0xFFFFFFFF) : const Color(0x00FFFFFF),
        border: Border.all(color: const Color(0xFFFFFFFF), width: border),
      ),
    );
  }
}

class _KeyButton extends StatefulWidget {
  const _KeyButton({
    required this.digit,
    required this.letters,
    required this.raised,
    required this.k,
    required this.onTap,
  });

  final String digit;
  final (String, String)? letters;

  /// Цифра выше центра (место под буквы), как у всех кнопок кроме «0».
  final bool raised;
  final double k;
  final VoidCallback onTap;

  @override
  State<_KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<_KeyButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final letters = widget.letters;

    Widget lettersLine(String text, double dy) {
      final spacing = 2.0 * k;
      return Transform.translate(
        offset: Offset(0, dy),
        child: Padding(
          // letterSpacing добавляет отступ и после последней буквы —
          // компенсируем, чтобы строка стояла ровно по центру.
          padding: EdgeInsets.only(left: spacing),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 10.5 * k,
              fontWeight: FontWeight.w700,
              letterSpacing: spacing,
              height: 1.0,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedContainer(
        // Подсветка появляется сразу и гаснет плавно, как в iOS.
        duration: Duration(milliseconds: _pressed ? 0 : 280),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _pressed ? const Color(0x66FFFFFF) : const Color(0x26FFFFFF),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: Offset(0, widget.raised ? -12.6 * k : 0),
              child: Text(
                widget.digit,
                style: TextStyle(fontSize: 38 * k, fontWeight: FontWeight.w300, height: 1.0),
              ),
            ),
            if (letters != null) ...[
              lettersLine(letters.$1, 12 * k),
              lettersLine(letters.$2, 24 * k),
            ],
          ],
        ),
      ),
    );
  }
}
