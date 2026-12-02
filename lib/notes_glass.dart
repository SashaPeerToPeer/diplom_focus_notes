import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import 'icon_scale_route.dart' show CriticallyDampedSpringCurve;

// ─────────────────────────────────────────────
// Светлое «жидкое стекло» iOS 27 для «Заметок»: круглые кнопки,
// капсулы, перетекание кнопок между экранами, переход страниц и меню «…».
// Замеры — docs/NOTES_REDESIGN_PLAN.md.
// ─────────────────────────────────────────────

/// Тёмный цвет значков на стекле (≈ #2E2D32 в кадре).
const Color kGlassIconColor = Color(0xFF1C1C1E);

/// Золотой акцент «Заметок» iOS 27 (кнопка «Готово», курсор).
const Color kNotesGold = Color(0xFFD6A70C);

/// Значок SF-толщины: у Cupertino-значков штрих тоньше, чем в iOS,
/// поэтому он чуть «утолщается» тенями без размытия.
class GlassIcon extends StatelessWidget {
  const GlassIcon(this.icon, {super.key, this.size = 24, this.color = kGlassIconColor});

  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const d = 0.35;
    return Icon(icon, size: size, color: color, shadows: [
      for (final o in const [Offset(d, 0), Offset(-d, 0), Offset(0, d), Offset(0, -d)]) Shadow(color: color, offset: o),
    ]);
  }
}

/// Стеклянная поверхность: лёгкое размытие, полупрозрачная светлая
/// заливка, тонкая серая обводка и белая линия за ней.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.radius, this.tint, this.child});

  final double radius;

  /// Цветное стекло (кнопка «Готово»). Без него — светлое.
  final Color? tint;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [
          BoxShadow(color: Color(0x0F000000), blurRadius: 14, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: CustomPaint(
            painter: _GlassPainter(radius: radius, tint: tint),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({required this.radius, this.tint});

  final double radius;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    if (tint != null) {
      canvas.drawRRect(rr, Paint()..color = tint!);
      // Блик сверху, как у цветного стекла.
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter,
              const [Color(0x40FFFFFF), Color(0x00FFFFFF)]),
      );
    } else {
      // Внутри 246–252 на белом и чуть светлее фона на сиреневом.
      canvas.drawRRect(rr, Paint()..color = const Color(0x8CF6F6F8));
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = ui.Gradient.radial(rect.center, size.longestSide * 0.6,
              const [Color(0x40FFFFFF), Color(0x00FFFFFF)]),
      );
    }
    canvas.drawRRect(
      rr.deflate(0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = tint != null ? const Color(0x22000000) : const Color(0x26000000),
    );
    canvas.drawRRect(
      rr.deflate(1.3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xB3FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.radius != radius || old.tint != tint;
}

/// Стеклянная капсула (или круг, если ширина равна высоте) с содержимым.
/// Её содержимое при перелёте [Hero] плавно меняется на содержимое
/// капсулы того же места на другом экране, а форма перетекает.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.tint,
    this.align = Alignment.center,
  });

  final double width;
  final double height;
  final Widget child;
  final Color? tint;

  /// К какому краю прижато содержимое при перетекании формы.
  final Alignment align;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: GlassSurface(radius: height / 2, tint: tint, child: child),
    );
  }
}

/// Стеклянная кнопка-капсула, которая перетекает между экранами «Заметок».
class GlassHero extends StatelessWidget {
  const GlassHero({super.key, required this.tag, required this.pill});

  final Object tag;
  final GlassPill pill;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: tag,
      transitionOnUserGestures: true,
      flightShuttleBuilder: _shuttle,
      child: pill,
    );
  }

  static Widget _shuttle(BuildContext flightContext, Animation<double> animation,
      HeroFlightDirection direction, BuildContext fromContext, BuildContext toContext) {
    final from = (fromContext.widget as Hero).child as GlassPill;
    final to = (toContext.widget as Hero).child as GlassPill;
    // animation всегда идёт 0→1 от экрана «снизу» к экрану «сверху».
    final bottom = direction == HeroFlightDirection.push ? from : to;
    final top = direction == HeroFlightDirection.push ? to : from;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value.clamp(0.0, 1.0);
        Color? tint;
        if (bottom.tint != null || top.tint != null) {
          tint = Color.lerp(bottom.tint ?? const Color(0x00FFFFFF), top.tint ?? const Color(0x00FFFFFF), t);
        }
        return LayoutBuilder(builder: (context, c) {
          return GlassSurface(
            radius: c.maxHeight / 2,
            tint: tint,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _morphContent(bottom, 1 - t),
                  _morphContent(top, t),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  /// Содержимое капсулы своего натурального размера, прижатое к краю;
  /// при смене — растворяется с лёгким размытием, как в iOS.
  static Widget _morphContent(GlassPill pill, double opacity) {
    if (opacity <= 0.01) return const SizedBox.shrink();
    final sigma = (1 - opacity) * 4;
    Widget content = OverflowBox(
      alignment: pill.align,
      minWidth: pill.width,
      maxWidth: pill.width,
      minHeight: pill.height,
      maxHeight: pill.height,
      child: pill.child,
    );
    if (sigma > 0.2) {
      content = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: content);
    }
    return Opacity(opacity: opacity, child: content);
  }
}

/// Шеврон «назад» на стеклянной кнопке (≈13×23 pt, скруглённые концы).
class BackChevron extends StatelessWidget {
  const BackChevron({super.key, this.color = kGlassIconColor});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(13, 22), painter: _ChevronPainter(color));
}

class _ChevronPainter extends CustomPainter {
  _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width - 1.5, 1.5)
      ..lineTo(1.5, size.height / 2)
      ..lineTo(size.width - 1.5, size.height - 1.5);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => old.color != color;
}

/// Три точки «…» (≈19×5 pt).
class MoreDots extends StatelessWidget {
  const MoreDots({super.key, this.color = kGlassIconColor});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(20, 5), painter: _DotsPainter(color));
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    final r = size.height / 2;
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(r + i * (size.width - 2 * r) / 2, r), r, p);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

/// Нажатие с лёгким затемнением, без всплеска — как у стеклянных кнопок.
class GlassTap extends StatefulWidget {
  const GlassTap({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<GlassTap> createState() => _GlassTapState();
}

class _GlassTapState extends State<GlassTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 1.08 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _down ? 0.75 : 1,
          duration: const Duration(milliseconds: 120),
          child: widget.child,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Переход между экранами «Заметок»
// ─────────────────────────────────────────────

/// Страница «Заметок»: новая выезжает справа со скруглёнными углами
/// и тенью, назад — свайпом от левого края.
class NotesPageRoute<T> extends PageRoute<T> {
  NotesPageRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  static const Duration duration = Duration(milliseconds: 480);
  static const Curve curve = CriticallyDampedSpringCurve(9.8); // замер push по 5 переходам: ω≈20.5 рад/с × 0,48 с

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      builder(context);

  @override
  Widget buildTransitions(
      BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    return _EdgeSwipeBack(
      route: this,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final v = animation.value;
          final moving = v < 1;
          final p = progress(animation, navigator);
          final w = MediaQuery.sizeOf(context).width;
          // Скруглены только левые углы: под ними виден экран снизу.
          // Справа под страницей пусто (экран снизу сдвинут влево), и на
          // прямоугольном экране (Android, браузер) скруглённые правые углы
          // показали бы чёрные уголки — на iPhone их прячет скругление экрана.
          const radius = BorderRadius.horizontal(left: Radius.circular(kScreenCornerRadius));
          // Дерево одинаковое и в покое, и в движении: иначе экран
          // пересоздаётся в конце перехода и теряет прокрутку и фокус.
          return Transform.translate(
            offset: Offset((1 - p) * w, 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, moving ? 0.12 : 0), blurRadius: 24)],
              ),
              child: ClipRRect(
                borderRadius: radius,
                clipBehavior: moving ? Clip.antiAlias : Clip.none,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  /// Положение страницы 0…1 с учётом кривой. Одно и то же для новой
  /// страницы и экрана под ней ([CoveredParallax]) — иначе при движении
  /// между ними открывается чёрная щель.
  static double progress(Animation<double> animation, NavigatorState? navigator) {
    final v = animation.value;
    if (v >= 1 || v <= 0 || (navigator?.userGestureInProgress ?? false)) return v;
    // Pop по замеру кадров: пружина ω≈17 рад/с (быстрый старт, затухание), не easeInOut.
    return animation.status == AnimationStatus.reverse ? 1 - const CriticallyDampedSpringCurve(6.5).transform(1 - v) : curve.transform(v);
  }

  // Управление свайпом назад.
  void _gestureStart() => navigator!.didStartUserGesture();

  void _gestureUpdate(double delta) => controller!.value -= delta;

  void _gestureEnd(double velocity) {
    final c = controller!;
    final pop = velocity > 1 || (velocity > -1 && c.value < 0.5);
    if (pop) {
      navigator!.pop();
      if (c.isAnimating) {
        c.animateBack(0, duration: Duration(milliseconds: (280 * c.value).round().clamp(80, 280)),
            curve: Curves.easeOut);
      }
    } else {
      c.animateTo(1, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    if (c.isAnimating) {
      late AnimationStatusListener l;
      l = (status) {
        navigator?.didStopUserGesture();
        c.removeStatusListener(l);
      };
      c.addStatusListener(l);
    } else {
      navigator!.didStopUserGesture();
    }
  }
}

/// Радиус углов экрана iPhone 14 — с ним выезжает новая страница.
const double kScreenCornerRadius = 47.33;

/// Свайп назад от левого края экрана (как в iOS).
class _EdgeSwipeBack extends StatefulWidget {
  const _EdgeSwipeBack({required this.route, required this.child});

  final NotesPageRoute<dynamic> route;
  final Widget child;

  @override
  State<_EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<_EdgeSwipeBack> {
  bool _active = false;

  bool get _enabled =>
      widget.route.isCurrent && !widget.route.isFirst && !(widget.route.navigator?.userGestureInProgress ?? false);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          width: 20,
          top: 0,
          bottom: 0,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) {
              if (!_enabled) return;
              _active = true;
              widget.route._gestureStart();
            },
            onHorizontalDragUpdate: (d) {
              if (!_active) return;
              widget.route._gestureUpdate(d.primaryDelta! / context.size!.width);
            },
            onHorizontalDragEnd: (d) {
              if (!_active) return;
              _active = false;
              widget.route._gestureEnd(d.velocity.pixelsPerSecond.dx / context.size!.width);
            },
            onHorizontalDragCancel: () {
              if (!_active) return;
              _active = false;
              widget.route._gestureEnd(0);
            },
          ),
        ),
      ],
    );
  }
}

/// Экран под новой страницей: сдвигается влево и чуть темнеет.
class CoveredParallax extends StatelessWidget {
  const CoveredParallax({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final secondary = route?.secondaryAnimation;
    if (secondary == null) return child;
    return AnimatedBuilder(
      animation: secondary,
      child: child,
      builder: (context, child) {
        // Без раннего выхода: дерево не меняет форму, состояние экрана
        // (прокрутка) сохраняется.
        final p = NotesPageRoute.progress(secondary, route?.navigator);
        final w = MediaQuery.sizeOf(context).width;
        return Transform.translate(
          offset: Offset(-0.25 * w * p, 0),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child!,
              Positioned.fill(
                child: IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.1 * p))),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Меню «…» (поповер из кнопки)
// ─────────────────────────────────────────────

class NotesMenuItem {
  const NotesMenuItem(this.icon, this.title, {this.subtitle, this.chevron = false, this.dividerAfter = false});

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool chevron;
  final bool dividerAfter;
}

/// Показать меню «…», выросшее из правого верхнего угла [anchor].
Future<void> showNotesMenu(BuildContext context, {required Rect anchor, required List<NotesMenuItem> items}) {
  return Navigator.of(context).push(_NotesMenuRoute(anchor: anchor, items: items));
}

class _NotesMenuRoute extends PopupRoute<void> {
  _NotesMenuRoute({required this.anchor, required this.items});

  final Rect anchor;
  final List<NotesMenuItem> items;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Закрыть меню';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);  // в записи рост меню почти мгновенный (ω≈30), перелёт ≈3 %

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 110); // замер: закрытие за 110 мс, easeOutQuart

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    final size = MediaQuery.sizeOf(context);
    const width = 250.7; // замер: меню x124.3…375
    final right = size.width - anchor.right;
    return Stack(
      children: [
        Positioned(
          top: anchor.top,
          right: right,
          width: math.min(width, size.width - 2 * right),
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final v = animation.value;
              final opening = animation.status != AnimationStatus.reverse;
              final p = opening ? const CriticallyDampedSpringCurve(12).transform(v) : 1 - Curves.easeOutQuart.transform(1 - v);
              return Opacity(
                opacity: Curves.easeOut.transform(math.min(1, v * 2.5)),
                child: Transform.scale(
                  scale: 0.25 + 0.75 * p,
                  alignment: Alignment.topRight,
                  child: child,
                ),
              );
            },
            child: _NotesMenu(items: items),
          ),
        ),
      ],
    );
  }
}

class _NotesMenu extends StatelessWidget {
  const _NotesMenu({required this.items});

  final List<NotesMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(34);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 40, offset: Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xEBFCFBFF),
              borderRadius: r,
              border: Border.all(color: const Color(0x14000000), width: 0.6),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in items) ...[
                  _MenuRow(item: item),
                  if (item.dividerAfter)
                    Container(
                      height: 0.8,
                      margin: const EdgeInsets.fromLTRB(24, 6, 24, 6),
                      color: const Color(0x1F000000),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({required this.item});

  final NotesMenuItem item;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTap: () {
        setState(() => _down = false);
        Navigator.of(context).pop();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _down ? const Color(0x14000000) : const Color(0x00000000),
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
        child: Row(
          children: [
            SizedBox(width: 26, child: GlassIcon(item.icon, size: 23)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.title,
                      style: const TextStyle(fontSize: 19.5, height: 1.24, color: kGlassIconColor)),
                  if (item.subtitle != null)
                    Text(item.subtitle!,
                        style: const TextStyle(fontSize: 16, height: 1.25, color: Color(0xFF8A8A8E))),
                ],
              ),
            ),
            if (item.chevron) ...[
              const SizedBox(width: 6),
              const GlassIcon(CupertinoIcons.chevron_right, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}
