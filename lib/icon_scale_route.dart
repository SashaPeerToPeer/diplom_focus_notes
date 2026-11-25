import 'dart:math' as math;
import 'dart:ui' show lerpDouble, ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Открытие приложения из иконки, как в iOS.
///
/// Параметры сняты покадрово с видео iPhone (30 к/с):
/// - открытие ≈ 0,55 с: рамка карточки идёт из рамки иконки в экран по
///   критически демпфированной пружине (ω ≈ 16,5 рад/с) — почти весь путь
///   за 0,27 с, дальше мягкое «доезжание» без отскока;
/// - закрытие ≈ 0,4 с, почти равномерно;
/// - по высоте карточка растёт мягче, чем по ширине (ω·T ≈ 7,8 против
///   9,1), а при закрытии по высоте сжимается быстрее, чем по ширине;
/// - иконка сменяется содержимым, когда карточка вырастает на 20–35 %
///   пути (и обратно при закрытии);
/// - содержимое масштабируется по ширине карточки, прижато к верху,
///   низ обрезается; углы скруглены до самого конца;
/// - главный экран под карточкой отдаляется, размывается и темнеет
///   (см. [LaunchBackdrop]).
class IconScaleRoute extends PageRouteBuilder {
  IconScaleRoute({
    required this.child,
    required this.startPosition,
    required this.startSize,
    required this.iconImage,
    super.settings,
  }) : super(
          pageBuilder: (context, animation, secondaryAnimation) => child,
          opaque: false,
          transitionDuration: openDuration,
          reverseTransitionDuration: closeDuration,
          transitionsBuilder: (context, animation, secondaryAnimation, routeChild) {
            final progress = CurvedAnimation(
              parent: animation,
              curve: openCurve,
              reverseCurve: Curves.linear,
            );
            final vertical = CurvedAnimation(
              parent: animation,
              curve: openCurveVertical,
              reverseCurve: closeCurveVertical,
            );
            return AnimatedBuilder(
              animation: progress,
              builder: (context, _) => _AppLaunchFrame(
                progress: progress.value,
                verticalProgress: vertical.value,
                completed: animation.status == AnimationStatus.completed,
                iconCenter: startPosition,
                iconSize: startSize,
                iconImage: iconImage,
                child: routeChild,
              ),
            );
          },
        );

  final Widget child;
  final Offset startPosition;
  final double startSize;

  /// Картинка иконки, из которой «вырастает» экран.
  final ImageProvider iconImage;

  static const Duration openDuration = Duration(milliseconds: 550);
  static const Duration closeDuration = Duration(milliseconds: 400);

  /// По ширине: ω·T = 16,5 рад/с × 0,55 с.
  static const Curve openCurve = CriticallyDampedSpringCurve(9.1);

  /// По высоте при открытии — мягче, чем по ширине.
  static const Curve openCurveVertical = CriticallyDampedSpringCurve(7.8);

  /// По высоте при закрытии: значение анимации идёт 1 → 0, степень > 1
  /// сжимает высоту быстрее ширины.
  static const Curve closeCurveVertical = _PowerCurve(1.3);

  /// Передаёт состояние анимации главному экрану через [launchBackdrop].
  /// Слушатель вызывается на тиках анимации, а не во время build.
  @override
  Animation<double> createAnimation() {
    final animation = super.createAnimation();
    void update() {
      final status = animation.status;
      if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
        // Приложение открыто целиком или уже закрыто — фон не трогаем
        // (под открытым экраном фильтр только тратил бы ресурсы).
        launchBackdrop.value = LaunchBackdrop.identity;
        return;
      }
      final closing = status == AnimationStatus.reverse;
      final p = closing ? animation.value : openCurve.transform(animation.value);
      launchBackdrop.value = LaunchBackdrop.at(p, closing: closing);
    }

    animation
      ..addListener(update)
      ..addStatusListener((_) => update());
    return animation;
  }
}

/// Что происходит с главным экраном, пока над ним открывается приложение.
///
/// Замерено по видео iPhone на полосе дока (куда карточка заходит позже
/// всего), [p] — доля пути карточки по ширине:
/// - открыто целиком: экран отдалён до 90 %, размыт (σ ≈ 20 pt) и затемнён
///   до ~35 % яркости;
/// - при открытии эффекты нарастают с отставанием от карточки;
/// - при закрытии уходят раньше, чем карточка превращается в иконку.
@immutable
class LaunchBackdrop {
  const LaunchBackdrop({this.scale = 1, this.blur = 0, this.darkness = 0});

  /// Масштаб главного экрана относительно центра (1 — как есть).
  final double scale;

  /// Размытие (сигма в логических пикселях).
  final double blur;

  /// Затемнение: прозрачность чёрного слоя поверх (0..1).
  final double darkness;

  static const LaunchBackdrop identity = LaunchBackdrop();

  static const double _maxZoomOut = 0.10;
  static const double _maxBlur = 20;
  static const double _maxDarkness = 0.65;

  factory LaunchBackdrop.at(double p, {required bool closing}) {
    p = p.clamp(0.0, 1.0);
    double ramp(double from, double to) => ((p - from) / (to - from)).clamp(0.0, 1.0);
    double pow(double e) => math.pow(p, e).toDouble();

    return closing
        ? LaunchBackdrop(
            scale: 1 - _maxZoomOut * ramp(0, 0.45),
            blur: _maxBlur * ramp(0.05, 0.60),
            darkness: _maxDarkness * ramp(0.10, 0.70),
          )
        : LaunchBackdrop(
            scale: 1 - _maxZoomOut * pow(2.2),
            blur: _maxBlur * pow(1.6),
            darkness: _maxDarkness * pow(1.2),
          );
  }

  @override
  bool operator ==(Object other) =>
      other is LaunchBackdrop && other.scale == scale && other.blur == blur && other.darkness == darkness;

  @override
  int get hashCode => Object.hash(scale, blur, darkness);
}

/// Текущее состояние фона под открывающимся приложением.
/// Его слушает главный экран (см. [LaunchBackdropView]).
final ValueNotifier<LaunchBackdrop> launchBackdrop = ValueNotifier(LaunchBackdrop.identity);

/// Применяет [launchBackdrop] к главному экрану.
///
/// [background] (обои) только размывается и темнеет — так края экрана
/// остаются заполненными, как на видео. [foreground] (иконки, док)
/// ещё и отдаляется к центру экрана.
class LaunchBackdropView extends StatelessWidget {
  const LaunchBackdropView({super.key, required this.background, required this.foreground});

  final Widget background;
  final Widget foreground;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LaunchBackdrop>(
      valueListenable: launchBackdrop,
      builder: (context, b, _) {
        // Структура дерева постоянная — иначе главный экран терял бы
        // состояние (например, текущую страницу).
        return Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              enabled: b.blur > 0,
              imageFilter: ImageFilter.blur(sigmaX: b.blur, sigmaY: b.blur, tileMode: TileMode.clamp),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  background,
                  Transform.scale(scale: b.scale, child: foreground),
                ],
              ),
            ),
            IgnorePointer(
              child: ColoredBox(color: Colors.black.withValues(alpha: b.darkness)),
            ),
          ],
        );
      },
    );
  }
}

class _PowerCurve extends Curve {
  const _PowerCurve(this.power);

  final double power;

  @override
  double transformInternal(double t) => math.pow(t, power).toDouble();
}

/// Кривая критически демпфированной пружины: 1 − (1 + kt)·e^(−kt),
/// нормированная так, что в t = 1 значение ровно 1.
class CriticallyDampedSpringCurve extends Curve {
  const CriticallyDampedSpringCurve(this.k);

  /// Жёсткость за всё время анимации (ω·T). Чем больше, тем быстрее старт.
  final double k;

  @override
  double transformInternal(double t) {
    double raw(double x) => 1 - (1 + x) * math.exp(-x);
    return raw(k * t) / raw(k);
  }
}

class _AppLaunchFrame extends StatelessWidget {
  const _AppLaunchFrame({
    required this.progress,
    required this.verticalProgress,
    required this.completed,
    required this.iconCenter,
    required this.iconSize,
    required this.iconImage,
    required this.child,
  });

  /// 0 — карточка размером с иконку, 1 — во весь экран (по ширине).
  final double progress;

  /// То же по высоте.
  final double verticalProgress;
  final bool completed;
  final Offset iconCenter;
  final double iconSize;
  final ImageProvider iconImage;
  final Widget child;

  /// Радиус углов иконки и радиус карточки во весь экран
  /// (примерно как у скруглённых углов дисплея iPhone).
  /// Скругление иконки — доля стороны, как у iOS (≈ 22 %).
  static const double _iconRadiusFactor = 0.2237;
  static const double _fullRadius = 40;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    // Структура дерева одинакова во всех фазах: иначе Flutter пересоздал
    // бы открываемый экран (потерял состояние) в начале и в конце анимации.
    final p = completed ? 1.0 : progress.clamp(0.0, 1.0);
    final pv = completed ? 1.0 : verticalProgress.clamp(0.0, 1.0);
    final icon = Rect.fromCenter(center: iconCenter, width: iconSize, height: iconSize);
    final rect = Rect.fromLTRB(
      lerpDouble(icon.left, 0, p)!,
      lerpDouble(icon.top, 0, pv)!,
      lerpDouble(icon.right, screen.width, p)!,
      lerpDouble(icon.bottom, screen.height, pv)!,
    );

    double smooth(double from, double to) {
      final x = ((p - from) / (to - from)).clamp(0.0, 1.0);
      return x * x * (3 - 2 * x);
    }

    final contentOpacity = smooth(0.2, 0.35);
    // У открытого экрана углы прямые; во время анимации — скруглённые.
    final radius = completed ? 0.0 : lerpDouble(iconSize * _iconRadiusFactor, _fullRadius, p)!;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fromRect(
          rect: rect,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Содержимое раскладывается под полный экран, а карточка его
                // только масштабирует по ширине — как снимок приложения в iOS.
                Opacity(
                  opacity: contentOpacity,
                  child: FittedBox(
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: screen.width,
                      height: screen.height,
                      child: Material(type: MaterialType.transparency, child: child),
                    ),
                  ),
                ),
                if (contentOpacity < 1)
                  IgnorePointer(
                    child: Opacity(
                      opacity: 1 - contentOpacity,
                      child: Image(image: iconImage, fit: BoxFit.cover),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Открывает [child] переходом [IconScaleRoute] от иконки с ключом [iconKey].
/// Если позицию иконки получить не удалось, открывает обычным переходом.
void openFromIcon(
  BuildContext context, {
  required GlobalKey iconKey,
  required double iconSize,
  required ImageProvider iconImage,
  required Widget child,
}) {
  final renderBox = iconKey.currentContext?.findRenderObject() as RenderBox?;
  if (renderBox == null) {
    Navigator.of(context).push(CupertinoPageRoute(builder: (_) => child));
    return;
  }
  final position = renderBox.localToGlobal(Offset.zero);
  final iconCenter = position + Offset(renderBox.size.width / 2, renderBox.size.height / 2);
  Navigator.of(context).push(
    IconScaleRoute(
      startPosition: iconCenter,
      startSize: iconSize,
      iconImage: iconImage,
      child: child,
    ),
  );
}
