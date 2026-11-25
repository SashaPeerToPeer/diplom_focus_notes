import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_screen.dart' show HomeMetrics, withBadge;

/// Папки на главном экране, как в iOS (замеры с видео iPhone):
///
/// Закрытая — квадрат размером с иконку: размытые обои за ним, сверху
/// белая дымка ≈ 9 % и тонкая светлая обводка; внутри сетка 3×3 мини-
/// иконок (13,7 pt при иконке 63,35, шаг 16,5, поле 7,8). Обои при
/// листании меняются за ней «на ходу» — это настоящее размытие того, что
/// под папкой.
///
/// Открытая — панель ≈ 292×335 pt по центру (поля ≈ 49 по бокам), белая
/// дымка ≈ 22 %, скругление ≈ 38; внутри обычные иконки 63 pt в сетке по
/// 3 (шаг 91 × 106) с подписями и бейджами; над панелью — название
/// (≈ 34 pt, жирное, по левому краю первой иконки). Экран за ней
/// размывается и темнеет на ≈ 13 %. Открывается ≈ 0,3 с: панель растёт из
/// значка папки; закрывается нажатием мимо панели.

/// Картинка иконки или значок папки — для всех мест, где рисуются иконки.
Widget iconOrFolder(AppearanceData look, HomeIcon icon, double size, {double? radius, bool blur = true}) {
  final r = radius ?? size * 0.2237;
  if (look.isFolder(icon)) return FolderIcon(look: look, folder: icon, size: size, radius: r, blur: blur);
  return ClipRRect(
    borderRadius: BorderRadius.circular(r),
    child: Image(image: look.iconImage(icon), width: size, height: size, fit: BoxFit.cover),
  );
}

/// Закрытая папка: матовое стекло и мини-иконки 3×3.
class FolderIcon extends StatelessWidget {
  const FolderIcon({
    super.key,
    required this.look,
    required this.folder,
    required this.size,
    required this.radius,
    this.blur = true,
  });

  final AppearanceData look;
  final HomeIcon folder;
  final double size;
  final double radius;

  /// Размывать то, что под папкой (на главном экране). В списках настроек
  /// на светлом фоне — просто полупрозрачный серый квадрат.
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final k = size / 63.35;
    final mini = 13.7 * k;
    final pitch = 16.5 * k;
    final pad = (size - (2 * pitch + mini)) / 2;
    final icons = look.folderIcons(folder).take(kMaxIconsPerFolder).toList();

    final glass = blur
        ? BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 6 * k, sigmaY: 6 * k),
            child: const ColoredBox(color: Color(0x1FFFFFFF)),
          )
        : const ColoredBox(color: Color(0x6E8E8E93));

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            Positioned.fill(child: glass),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(color: const Color(0x2EFFFFFF), width: math.max(0.6, 0.8 * k)),
                ),
              ),
            ),
            for (var i = 0; i < icons.length; i++)
              Positioned(
                left: pad + (i % 3) * pitch,
                top: pad + (i ~/ 3) * pitch,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(mini * 0.2237),
                  child: Image(image: look.iconImage(icons[i]), width: mini, height: mini, fit: BoxFit.cover),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Открыть папку: панель вырастает из значка (его положение — по
/// [iconKey]).
Future<void> openFolder(BuildContext context, {required GlobalKey iconKey, required HomeIcon folder}) {
  final box = iconKey.currentContext?.findRenderObject() as RenderBox?;
  final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(context).push(FolderRoute(folder: folder, from: from));
}

class FolderRoute extends PageRouteBuilder<void> {
  FolderRoute({required this.folder, required this.from})
      : super(
          opaque: false,
          barrierDismissible: false,
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (context, animation, secondary) => _OpenFolder(folder: folder, from: from, animation: animation),
        );

  final HomeIcon folder;
  final Rect? from;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation,
          Widget child) =>
      child;
}

class _OpenFolder extends StatelessWidget {
  const _OpenFolder({required this.folder, required this.from, required this.animation});

  final HomeIcon folder;
  final Rect? from;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final m = HomeMetrics(screen, MediaQuery.paddingOf(context));
    final look = AppearanceStore.instance.value;
    final s = m.scale;

    // Панель: поля ≈ 49 по бокам (на 390), высота 335, центр чуть ниже
    // середины экрана (≈ 51 %).
    final panelW = math.min(screen.width - 2 * 49 * (screen.width / 390), 292 * s * 1.25);
    final panelH = 335 * s;
    final to = Rect.fromCenter(center: Offset(screen.width / 2, screen.height * 0.511), width: panelW, height: panelH);
    final start = from ?? Rect.fromCenter(center: to.center, width: m.iconSize, height: m.iconSize);

    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

    return AnimatedBuilder(
      animation: curve,
      builder: (context, _) {
        final t = curve.value;
        final rect = Rect.lerp(start, to, t)!;
        final radius = ui.lerpDouble(m.iconRadius, 38 * s, t)!;
        final labelsOpacity = ((t - 0.5) / 0.5).clamp(0.0, 1.0);

        return Stack(
          children: [
            // Экран за папкой размывается и темнеет; нажатие мимо — закрыть.
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('folder-backdrop'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 28 * t, sigmaY: 28 * t),
                  child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.13 * t)),
                ),
              ),
            ),
            // Название над панелью.
            Positioned(
              left: to.left + 23.4 * s,
              right: to.left,
              top: to.top - 64 * s,
              child: Opacity(
                opacity: labelsOpacity,
                child: Text(
                  look.iconLabel(folder),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 34 * s,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: const Color(0xFFFFFFFF),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            // Панель: содержимое разложено в полном размере и масштабируется
            // вместе с панелью — при открытии мини-сетка вырастает в иконки.
            Positioned.fromRect(
              rect: rect,
              child: GestureDetector(
                onTap: () {}, // нажатие по панели не закрывает
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Stack(
                    children: [
                      const Positioned.fill(child: ColoredBox(color: Color(0x38FFFFFF))),
                      Positioned.fill(
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: SizedBox(
                            width: to.width,
                            height: to.height,
                            child: _FolderPanelContent(
                              look: look,
                              folder: folder,
                              m: m,
                              labelsOpacity: labelsOpacity,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FolderPanelContent extends StatelessWidget {
  const _FolderPanelContent({required this.look, required this.folder, required this.m, required this.labelsOpacity});

  final AppearanceData look;
  final HomeIcon folder;
  final HomeMetrics m;
  final double labelsOpacity;

  @override
  Widget build(BuildContext context) {
    final s = m.scale;
    final icons = look.folderIcons(folder);
    final pitchX = 91 * s;
    final pitchY = 106 * s;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < icons.length; i++)
          Positioned(
            left: 23.4 * s + (i % 3) * pitchX - (pitchX - m.iconSize) / 2,
            top: 16 * s + (i ~/ 3) * pitchY,
            width: pitchX,
            child: Column(
              key: ValueKey('folder-item-${icons[i].id}'),
              mainAxisSize: MainAxisSize.min,
              children: [
                withBadge(iconOrFolder(look, icons[i], m.iconSize, radius: m.iconRadius), look.badgeFor(icons[i]), m),
                SizedBox(height: m.labelGap),
                Opacity(
                  opacity: labelsOpacity,
                  child: Text(
                    look.iconLabel(icons[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: m.labelSize,
                      height: 1.25,
                      letterSpacing: 0,
                      color: const Color(0xFFFFFFFF),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
