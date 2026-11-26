import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_screen.dart' show HomeMetrics, withBadge;

/// Папки на главном экране, как в iOS 26/27 (Liquid Glass).
///
/// Числа — из LIQUID_GLASS_SPEC.md (подбор по кадрам записи экрана
/// iPhone, экран 390×844 pt):
/// - фон под открытой папкой: размытие σ 8,67 + матрица [_folderBg]
///   (яркость ×0,706 +8,7), нарастает радиусом за 0,1 с;
/// - стекло панели: ещё σ 5,33 поверх + матрица [_folderGlass]
///   (+26,8 к яркости, насыщенность ×1,136);
/// - форма — суперэллипс («непрерывные» углы Apple), R 51 у панели;
/// - кромка: светлая линия сверху и снизу, тёмная волосяная по бокам,
///   внутреннее свечение;
/// - открытие — критически демпфированная пружина ω = 20 (≈ 0,4 с),
///   содержимое растёт из мини-иконки ×0,2105 → 1; закрытие ≈ 0,15 с,
///   стекло отстаёт от содержимого;
/// - пока папка открыта, её значок на экране скрыт.
///
/// Преломление на кромке (§2 спецификации) требует фрагментного шейдера —
/// он работает только с Impeller на телефоне, в браузере не поддерживается;
/// здесь его нет.

// ── материалы (§1.1) ──

const List<double> _identity = [
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0, //
  0, 0, 1, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// Фон под открытой папкой (после размытия σ 8,67).
const List<double> _folderBg = [
  0.706, 0, 0, 0, 8.7, //
  0, 0.706, 0, 0, 8.7, //
  0, 0, 0.706, 0, 8.7, //
  0, 0, 0, 1, 0, //
];

/// Стекло панели папки (после размытия σ 5,33 по уже размытому фону).
const List<double> _folderGlass = [
  1.1004, -0.0967, -0.0098, 0, 26.8, //
  -0.0287, 1.0325, -0.0098, 0, 26.8, //
  -0.0287, -0.0967, 1.1194, 0, 26.8, //
  0, 0, 0, 1, 0, //
];

/// Закрытая папка на экране: тот же материал, но слабее — по записи
/// (+≈21 над обоями: 30 → 51).
const List<double> _folderIconGlass = [
  1.1004, -0.0967, -0.0098, 0, 20, //
  -0.0287, 1.0325, -0.0098, 0, 20, //
  -0.0287, -0.0967, 1.1194, 0, 20, //
  0, 0, 0, 1, 0, //
];

List<double> _lerpMatrix(List<double> to, double t) =>
    [for (var i = 0; i < 20; i++) _identity[i] + (to[i] - _identity[i]) * t];

/// Размытие + цветовая матрица (сначала размытие, потом цвет), с краями
/// «повтором» пикселей, как в iOS.
ui.ImageFilter _material(double sigma, List<double> matrix) => ui.ImageFilter.compose(
      outer: ui.ColorFilter.matrix(matrix),
      inner: ui.ImageFilter.blur(sigmaX: math.max(sigma, 0.01), sigmaY: math.max(sigma, 0.01), tileMode: TileMode.clamp),
    );

/// Какая папка сейчас открыта (её значок на экране прячется).
final ValueNotifier<String?> openFolderId = ValueNotifier<String?>(null);

/// Картинка иконки или значок папки — для всех мест, где рисуются иконки.
Widget iconOrFolder(AppearanceData look, HomeIcon icon, double size, {double? radius, bool blur = true}) {
  final r = radius ?? size * 0.2237;
  if (look.isFolder(icon)) return FolderIcon(look: look, folder: icon, size: size, radius: r, blur: blur);
  return ClipRRect(
    borderRadius: BorderRadius.circular(r),
    child: Image(image: look.iconImage(icon), width: size, height: size, fit: BoxFit.cover),
  );
}

/// Геометрия мини-сетки в значке папки (§5): мини-иконка 13,33 при значке
/// 63,33, отступ +9,0 / +9,33, шаг 16.
({double mini, double pitch, double padX, double padY}) _miniGrid(double size) {
  final k = size / 63.33;
  return (mini: 13.33 * k, pitch: 16 * k, padX: 9.0 * k, padY: 9.33 * k);
}

/// Закрытая папка: стекло (размытые обои за ней) и мини-иконки 3×3.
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
    final g = _miniGrid(size);
    final icons = look.folderIcons(folder).take(kMaxIconsPerFolder).toList();
    final shape = BorderRadius.circular(radius);

    return SizedBox(
      width: size,
      height: size,
      child: ClipRSuperellipse(
        borderRadius: shape,
        child: Stack(
          children: [
            Positioned.fill(
              child: blur
                  ? BackdropFilter(
                      filter: _material(10 * size / 63.33, _folderIconGlass),
                      child: const SizedBox.expand(),
                    )
                  : const ColoredBox(color: Color(0x6E8E8E93)),
            ),
            if (blur) Positioned.fill(child: CustomPaint(painter: _RimPainter(radius: radius, strength: 0.7))),
            for (var i = 0; i < icons.length; i++)
              Positioned(
                left: g.padX + (i % 3) * g.pitch,
                top: g.padY + (i ~/ 3) * g.pitch,
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(g.mini * 0.2237),
                  child: Image(image: look.iconImage(icons[i]), width: g.mini, height: g.mini, fit: BoxFit.cover),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Кромка стекла в тёмной теме (§3): сверху и снизу светлая линия,
/// огибающая углы и сходящая на нет к середине боков; по бокам тёмная
/// волосяная; внутреннее свечение сверху и снизу.
class _RimPainter extends CustomPainter {
  const _RimPainter({required this.radius, this.strength = 1});

  final double radius;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = ui.RSuperellipse.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipPath(Path()..addRSuperellipse(shape));

    // Внутреннее свечение: сверху белый 0,11 → 0 за 7 pt, снизу 0,10 → 0 за 6,5 pt.
    final glowTop = 7.0 * math.min(1, size.height / 100);
    final glowBottom = 6.5 * math.min(1, size.height / 100);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, glowTop),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, glowTop),
            [Color.fromRGBO(255, 255, 255, 0.11 * strength), const Color(0x00FFFFFF)]),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - glowBottom, size.width, glowBottom),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, size.height), Offset(0, size.height - glowBottom),
            [Color.fromRGBO(255, 255, 255, 0.10 * strength), const Color(0x00FFFFFF)]),
    );

    // Тёмная волосяная по всему контуру (видна по бокам, где нет светлой).
    canvas.drawPath(
      Path()..addRSuperellipse(shape.deflate(0.25)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = Color.fromRGBO(0, 0, 0, 0.45 * strength),
    );

    // Светлая линия: толстая сверху и снизу, исчезает к середине боков.
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        [
          Color.fromRGBO(255, 255, 255, 0.59 * strength),
          Color.fromRGBO(255, 255, 255, 0.12 * strength),
          const Color(0x00FFFFFF),
          const Color(0x00FFFFFF),
          Color.fromRGBO(255, 255, 255, 0.12 * strength),
          Color.fromRGBO(255, 255, 255, 0.52 * strength),
        ],
        const [0, 0.12, 0.32, 0.68, 0.88, 1],
      );
    canvas.drawPath(Path()..addRSuperellipse(shape.deflate(0.5)), light);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.radius != radius || old.strength != strength;
}

/// Открыть папку: панель вырастает из значка (его положение — по [iconKey]).
Future<void> openFolder(BuildContext context, {required GlobalKey iconKey, required HomeIcon folder}) {
  final box = iconKey.currentContext?.findRenderObject() as RenderBox?;
  final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(context).push(FolderRoute(folder: folder, from: from));
}

/// Длительность открытия: пружина ω = 20 доходит до ~1,0 к 0,43 с.
const Duration _openDuration = Duration(milliseconds: 450);
const Duration _closeDuration = Duration(milliseconds: 170);

class FolderRoute extends PageRouteBuilder<void> {
  FolderRoute({required this.folder, required this.from})
      : super(
          opaque: false,
          barrierDismissible: false,
          transitionDuration: _openDuration,
          reverseTransitionDuration: _closeDuration,
          pageBuilder: (context, animation, secondary) => _OpenFolder(folder: folder, from: from, animation: animation),
        );

  final HomeIcon folder;
  final Rect? from;

  @override
  TickerFuture didPush() {
    openFolderId.value = folder.id;
    return super.didPush();
  }

  @override
  bool didPop(void result) {
    // Значок возвращается сразу, как только папка начала закрываться.
    openFolderId.value = null;
    return super.didPop(result);
  }

  @override
  void dispose() {
    if (openFolderId.value == folder.id) openFolderId.value = null;
    super.dispose();
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation,
          Widget child) =>
      child;
}

/// Состояние анимации в момент времени: доли открытия стекла и
/// содержимого, проявление стекла, фона и заголовка.
typedef _FolderFrame = ({
  double contentP, // содержимое: 0 — в значке, 1 — в панели (левый/верхний край стекла)
  double glassP, // правый/нижний край стекла
  double glass, // стекло: 0..1
  double bg, // фон (радиус размытия и затемнение): 0..1
  double title, // заголовок: 0..1
});

/// Открытие (§7.1): t — секунды от нажатия.
_FolderFrame _openFrame(double t) {
  final p = 1 - (1 + 20 * t) * math.exp(-20 * t);
  final q = 1 - math.pow(1 - (t / 0.1).clamp(0.0, 1.0), 2).toDouble();
  return (
    contentP: p,
    glassP: p,
    glass: (t / 0.04).clamp(0.0, 1.0),
    bg: q,
    title: ((t - 0.09) / 0.16).clamp(0.0, 1.0),
  );
}

const Cubic _closeEase = Cubic(0.5, 0, 0.6, 1);
const Cubic _closeBgEase = Cubic(0.4, 0, 0.6, 1);

/// Закрытие (§7.2): t — секунды от начала закрытия.
_FolderFrame _closeFrame(double t) {
  double e(double x) => _closeEase.transform(x.clamp(0.0, 1.0));
  return (
    contentP: 1 - e((t - 0.02) / 0.09),
    glassP: 1 - e((t - 0.025) / 0.095),
    glass: 1 - ((t - 0.105) / 0.035).clamp(0.0, 1.0),
    bg: 1 - _closeBgEase.transform(((t - 0.07) / 0.10).clamp(0.0, 1.0)),
    title: 1 - ((t - 0.03) / 0.10).clamp(0.0, 1.0),
  );
}

/// Геометрия открытой папки на экране (§5, при 390×844 — панель
/// 46,67 / 249 / 296,67×346, по центру).
({Rect panel, double scale}) folderPanelGeometry(Size screen, HomeMetrics m) {
  final cs = math.min(screen.width, HomeMetrics.maxContentWidth) / 390;
  final w = 296.67 * cs;
  final h = 346 * m.scale;
  return (panel: Rect.fromCenter(center: Offset(screen.width / 2, screen.height / 2), width: w, height: h), scale: cs);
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
    final geo = folderPanelGeometry(screen, m);
    final to = geo.panel;
    final s = m.scale;
    final start = from ?? Rect.fromCenter(center: to.center, width: m.iconSize, height: m.iconSize);
    final mini = _miniGrid(start.width);

    // Первая иконка панели: +26,33 / +26 от края панели (§5).
    final firstIcon = Offset(26.33 * geo.scale, 26 * s);
    final minScale = mini.mini / m.iconSize; // ≈ 0,2105

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final closing = animation.status == AnimationStatus.reverse;
        final f = closing
            ? _closeFrame((1 - animation.value) * _closeDuration.inMicroseconds / 1e6)
            : _openFrame(animation.value * _openDuration.inMicroseconds / 1e6);

        // Стекло: левый/верхний край — за содержимым, правый/нижний — за
        // стеклом (при открытии они совпадают).
        final a = Rect.lerp(start, to, f.contentP)!;
        final b = Rect.lerp(start, to, f.glassP)!;
        final glassRect = Rect.fromLTRB(a.left, a.top, b.right, b.bottom);
        final radius = ui.lerpDouble(14.25 * start.width / 63.33, 51 * s, f.glassP)!;

        // Содержимое масштабируется равномерно; первая иконка — из первой
        // мини-иконки значка в своё место в панели.
        final scale = ui.lerpDouble(minScale, 1, f.contentP)!;
        final iconAt = Offset.lerp(
          start.topLeft + Offset(mini.padX, mini.padY),
          to.topLeft + firstIcon,
          f.contentP,
        )!;
        final origin = iconAt - firstIcon * scale;

        return Stack(
          children: [
            // Экран за папкой: размытие и затемнение нарастают радиусом;
            // нажатие мимо панели — закрыть.
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('folder-backdrop'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: BackdropFilter(
                  filter: _material(8.67 * f.bg, _lerpMatrix(_folderBg, f.bg)),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            // Название (§5): x-height 18,3 → ≈34,5 pt, на 25 pt правее края
            // панели, базовая линия на 35,7 pt выше панели.
            Positioned(
              left: to.left + 25 * geo.scale,
              right: to.left,
              top: to.top - 35.7 * s - 34.5 * s * 0.79,
              child: Opacity(
                opacity: f.title,
                child: Text(
                  look.iconLabel(folder),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 34.5 * s,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: const Color(0xFFFFFFFF),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            // Стекло панели.
            Positioned.fromRect(
              rect: glassRect,
              child: GestureDetector(
                onTap: () {}, // нажатие по панели не закрывает
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(radius),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: BackdropFilter(
                          filter: _material(5.33 * f.glass, _lerpMatrix(_folderGlass, f.glass)),
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Positioned.fill(
                        child: Opacity(
                          opacity: f.glass,
                          child: CustomPaint(painter: _RimPainter(radius: radius)),
                        ),
                      ),
                      // Содержимое, обрезанное по стеклу.
                      Positioned(
                        left: origin.dx - glassRect.left,
                        top: origin.dy - glassRect.top,
                        width: to.width,
                        height: to.height,
                        child: Transform.scale(
                          scale: scale,
                          alignment: Alignment.topLeft,
                          child: _FolderPanelContent(look: look, folder: folder, m: m, first: firstIcon),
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

/// Иконки в открытой папке (§5): первая +26,33 / +26 от края панели, шаг
/// 89,7 × 101,7, подписи и бейджи как на экране.
class _FolderPanelContent extends StatelessWidget {
  const _FolderPanelContent({required this.look, required this.folder, required this.m, required this.first});

  final AppearanceData look;
  final HomeIcon folder;
  final HomeMetrics m;
  final Offset first;

  @override
  Widget build(BuildContext context) {
    final cs = first.dx / 26.33;
    final pitchX = 89.7 * cs;
    final pitchY = 101.7 * m.scale;
    final icons = look.folderIcons(folder);
    final labelW = pitchX - 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < icons.length; i++)
          Positioned(
            left: first.dx + (i % 3) * pitchX - (labelW - m.iconSize) / 2,
            top: first.dy + (i ~/ 3) * pitchY,
            width: labelW,
            child: Column(
              key: ValueKey('folder-item-${icons[i].id}'),
              mainAxisSize: MainAxisSize.min,
              children: [
                withBadge(iconOrFolder(look, icons[i], m.iconSize, radius: m.iconRadius), look.badgeFor(icons[i]), m),
                SizedBox(height: m.labelGap),
                Text(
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
              ],
            ),
          ),
      ],
    );
  }
}
