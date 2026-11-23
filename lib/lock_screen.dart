// lib/lock_screen.dart
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;

/// Экран "как разблокировка" перед показом.
/// После ввода 6 цифр делает pushReplacement на [next].
class LockScreen extends StatefulWidget {
  final Widget next;

  const LockScreen({
    super.key,
    required this.next,
  });

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String enteredPin = '';

  void _onKeyPress(String value) {
    if (enteredPin.length >= 6) return;
    HapticFeedback.lightImpact();
    setState(() => enteredPin += value);

    if (enteredPin.length == 6) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          CupertinoPageRoute(builder: (_) => widget.next),
        );
      });
    }
  }

  void _deleteLast() {
    if (enteredPin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() => enteredPin = enteredPin.substring(0, enteredPin.length - 1));
  }

  void _cancel() {
    HapticFeedback.selectionClick();
    setState(() => enteredPin = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/background/background.jpg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
          BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(color: Colors.black.withOpacity(0.38)),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const double sidePadding = 16;
                const double rowGap = 18;
                const double maxKeySize = 84;
                const double minKeySize = 72;

                const double dotSize = 12;
                const double dotGap = 14;
                const double dotBorder = 1.4;

                const double bottomInset = 8;

                final double available = constraints.maxWidth - sidePadding * 2;

                double keySize = (available / 3);
                keySize = keySize.clamp(minKeySize, maxKeySize);

                double colGap = ((available - keySize * 3) / 2);
                colGap = colGap.clamp(10.0, 18.0);

                final double gridWidth = keySize * 3 + colGap * 2;

                final double leftCenter = keySize / 2;
                final double rightCenter = gridWidth - keySize / 2;
                double alignX(double x) => (2 * x / gridWidth) - 1;

                Widget keypadRow(List<String> row) {
                  return Row(
                    children: [
                      _KeyButton(
                        label: row[0],
                        letters: _getLetters(row[0]),
                        size: keySize,
                        onTap: () => _onKeyPress(row[0]),
                      ),
                      SizedBox(width: colGap),
                      _KeyButton(
                        label: row[1],
                        letters: _getLetters(row[1]),
                        size: keySize,
                        onTap: () => _onKeyPress(row[1]),
                      ),
                      SizedBox(width: colGap),
                      _KeyButton(
                        label: row[2],
                        letters: _getLetters(row[2]),
                        size: keySize,
                        onTap: () => _onKeyPress(row[2]),
                      ),
                    ],
                  );
                }

                return Stack(
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 10),
                        Icon(
                          CupertinoIcons.lock_fill,
                          size: 22,
                          color: Colors.white.withOpacity(0.95),
                        ),
                        const SizedBox(height: 26),
                        const Text(
                          'Введите код-пароль',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Для активации Face ID\nвведите код-пароль',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.white.withOpacity(0.85),
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 22),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(6, (i) {
                            final filled = i < enteredPin.length;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: dotGap / 2),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: dotSize,
                                height: dotSize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.9),
                                    width: dotBorder,
                                  ),
                                  color: filled ? Colors.white : Colors.transparent,
                                ),
                              ),
                            );
                          }),
                        ),

                        const SizedBox(height: 30),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: sidePadding),
                          child: Center(
                            child: SizedBox(
                              width: gridWidth,
                              child: Column(
                                children: [
                                  keypadRow(['1', '2', '3']),
                                  SizedBox(height: rowGap),
                                  keypadRow(['4', '5', '6']),
                                  SizedBox(height: rowGap),
                                  keypadRow(['7', '8', '9']),
                                  SizedBox(height: rowGap),
                                  Row(
                                    children: [
                                      SizedBox(width: keySize),
                                      SizedBox(width: colGap),
                                      _KeyButton(
                                        label: '0',
                                        letters: _getLetters('0'),
                                        size: keySize,
                                        onTap: () => _onKeyPress('0'),
                                      ),
                                      SizedBox(width: colGap),
                                      SizedBox(
                                        width: keySize,
                                        height: keySize,
                                        child: GestureDetector(
                                          onTap: _deleteLast,
                                          child: Center(
                                            child: Icon(
                                              CupertinoIcons.delete_left_fill,
                                              size: keySize * 0.36,
                                              color: Colors.white.withOpacity(0.92),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const Spacer(),
                        const SizedBox(height: 62),
                      ],
                    ),

                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: bottomInset,
                      child: Center(
                        child: SizedBox(
                          width: gridWidth,
                          child: SizedBox(
                            height: 44,
                            child: Stack(
                              children: [
                                Align(
                                  alignment: Alignment(alignX(leftCenter), 0),
                                  child: TextButton(
                                    onPressed: () {},
                                    child: Text(
                                      'SOS',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.75),
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment(alignX(rightCenter), 0),
                                  child: TextButton(
                                    onPressed: _cancel,
                                    child: Text(
                                      'Отменить',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.75),
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _getLetters(String num) {
    const map = {
      '2': 'АБВГ\nABC',
      '3': 'ДЕЖЗ\nDEF',
      '4': 'ИЙКЛ\nGHI',
      '5': 'МНОП\nJKL',
      '6': 'РСТУ\nMNO',
      '7': 'ФХЦЧ\nPQRS',
      '8': 'ШЩЪЫ\nTUV',
      '9': 'ЬЭЮЯ\nWXYZ',
    };
    return map[num] ?? '';
  }
}

class _KeyButton extends StatefulWidget {
  final String label;
  final String letters;
  final double size;
  final VoidCallback onTap;

  const _KeyButton({
    required this.label,
    required this.letters,
    required this.size,
    required this.onTap,
  });

  @override
  State<_KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<_KeyButton> {
  bool _pressed = false;

  void _setPressed(bool v) => setState(() => _pressed = v);

  @override
  Widget build(BuildContext context) {
    final bg = _pressed ? Colors.white.withOpacity(0.22) : Colors.white.withOpacity(0.12);

    return GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: widget.size * 0.46,
                  color: Colors.white,
                  fontWeight: FontWeight.w300,
                  height: 1.0,
                ),
              ),
              if (widget.letters.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  widget.letters,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: widget.size * 0.11,
                    color: Colors.white.withOpacity(0.78),
                    letterSpacing: 0.9,
                    height: 1.05,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
