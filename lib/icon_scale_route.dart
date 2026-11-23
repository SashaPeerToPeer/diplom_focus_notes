import 'dart:math' as math;
import 'dart:ui' show lerpDouble, ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Переход «иконка увеличивается и превращается в экран», как в iOS.
///
/// Карточка растёт от [startPosition] (центр иконки) и [startSize] до
/// полного экрана, фон размывается, иконка [iconAsset] в начале
/// перехода сменяется содержимым [child].
/// Подробности о подборе параметров — в ANIMATION_DOCS.md.
class IconScaleRoute extends PageRouteBuilder {
  final Widget child;
  final Offset startPosition;
  final double startSize;
  final String iconAsset;

  IconScaleRoute({
    required this.child,
    required this.startPosition,
    required this.startSize,
    required this.iconAsset,
    super.settings,
  }) : super(
    pageBuilder: (context, animation, secondaryAnimation) => child,
    opaque: false,
    transitionDuration: const Duration(milliseconds: 1000),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    transitionsBuilder: (context, animation, secondaryAnimation, routeChild) {
      final screenSize = MediaQuery.of(context).size;

      const iosOut = Cubic(0.20, 0.00, 0.00, 1.00);
      const iosIn  = Cubic(0.30, 0.00, 0.70, 1.00);

      final curved = CurvedAnimation(
        parent: animation,
        curve: iosOut,
        reverseCurve: iosIn,
      );

      final blurAnim = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
        reverseCurve: iosIn,
      );

      // ТВОЯ рабочая база: кроссфейд иконка -> контент
      const switchAt = 0.06;
      const switchDur = 0.08;
      double cross(double t) => ((t - switchAt) / switchDur).clamp(0.0, 1.0);

      // Скругление контента исчезает перед концом
      const contentRoundStart = 0.92;
      double contentRadius(double t) {
        final u = ((t - contentRoundStart) / (1.0 - contentRoundStart)).clamp(0.0, 1.0);
        final k = Curves.easeInCubic.transform(u);
        return lerpDouble(24.0, 0.0, k)!;
      }

      // ✅ МЯГКОСТЬ квадрата->прямоугольника: только scaleY контента после появления
      // В начале контент чуть “сплюснут” по Y, затем догоняет до 1.0
      double contentScaleY(double t) {
        const start = 0.08; // почти сразу после появления
        const end   = 0.7; // длительность смягчения
        final u = ((t - start) / (end - start)).clamp(0.0, 1.0);
        final k = Curves.easeOutCubic.transform(u);
        return lerpDouble(0.86, 1.0, k)!; // 0.82 сильнее, 0.90 слабее
      }

      Widget normalizedChild(BuildContext ctx) {
        return MediaQuery.removePadding(
          context: ctx,
          removeTop: true,
          child: Material(
            type: MaterialType.transparency,
            child: routeChild,
          ),
        );
      }

      return Stack(
        fit: StackFit.expand,
        children: [
          // фон + блюр
          AnimatedBuilder(
            animation: blurAnim,
            builder: (context, _) {
              final v = blurAnim.value;
              return IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24 * v, sigmaY: 24 * v),
                  child: Container(color: Colors.black.withValues(alpha: 0.18 * v)),
                ),
              );
            },
          ),

          // карточка
          AnimatedBuilder(
            animation: curved,
            builder: (context, _) {
              final t = curved.value.clamp(0.0, 1.0);
              final expandT = Curves.easeInOutCubic.transform(t);

              // ✅ НЕ трогаем геометрию: как в удачном варианте
              final currentW = lerpDouble(startSize, screenSize.width, expandT)!;
              final currentH = lerpDouble(startSize, screenSize.height, expandT)!;

              final centerX = lerpDouble(startPosition.dx, screenSize.width / 2, expandT)!;
              final centerY = lerpDouble(startPosition.dy, screenSize.height / 2, expandT)!;

              final leftRaw = centerX - currentW / 2;
              final topRaw  = centerY - currentH / 2;

              final maxLeft = math.max(0.0, screenSize.width - currentW);
              final maxTop  = math.max(0.0, screenSize.height - currentH);

              final left = leftRaw.clamp(0.0, maxLeft);
              final top  = topRaw.clamp(0.0, maxTop);

              final cardRadius = lerpDouble(24.0, 0.0, Curves.easeOutCubic.transform(t))!;

              final k = cross(t);
              final iconOpacity = (1.0 - k).clamp(0.0, 1.0);
              final contentOpacity = k.clamp(0.0, 1.0);

              final softBlur = (1.0 - k) * 3.0;
              final rContent = contentRadius(t);

              final scaleY = contentScaleY(t);

              return Positioned(
                left: left,
                top: top,
                width: currentW,
                height: currentH,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(cardRadius),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: iconOpacity,
                        child: Image.asset(iconAsset, fit: BoxFit.cover),
                      ),
                      Opacity(
                        opacity: contentOpacity,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: softBlur, sigmaY: softBlur),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(rContent),
                            child: ClipRect(
                              child: Transform.scale(
                                alignment: Alignment.topCenter,
                                scaleX: 1.0,
                                scaleY: scaleY, // ✅ вот это и есть “смягчение”
                                child: FittedBox(
                                  fit: BoxFit.cover, // ✅ база
                                  alignment: Alignment.topCenter,
                                  child: SizedBox(
                                    width: screenSize.width,
                                    height: screenSize.height,
                                    child: normalizedChild(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      );
    },
  );
}

/// Открывает [child] переходом [IconScaleRoute] от иконки с ключом [iconKey].
/// Если позицию иконки получить не удалось, открывает обычным переходом.
void openFromIcon(
  BuildContext context, {
  required GlobalKey iconKey,
  required double iconSize,
  required String iconAsset,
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
      iconAsset: iconAsset,
      child: child,
    ),
  );
}
