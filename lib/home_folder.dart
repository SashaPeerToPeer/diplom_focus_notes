import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show PipelineOwner;

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_screen.dart' show HomeMetrics, withBadge;

/// Папки на главном экране, как в iOS 26/27 (Liquid Glass).
///
/// Числа — из docs/LIQUID_GLASS_SPEC.md (подбор по кадрам записи экрана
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
/// Закрытая папка на экране (§14) — свой, более прозрачный материал:
/// обои σ 3,5 + матрица [_folderIconGlass] (насыщенность ×1,43, +27),
/// светлая кромка ≈1 pt сверху и снизу и преломление S 26 / D 15 по
/// формуле S·(1 − d/D)². Под значком только обои — поэтому преломление
/// сделано без шейдера: размытые обои ([GlassWallpaper]) рисуются через
/// деформированную сетку ([_RefractedGlass]), пересчитанную каждый кадр по
/// текущему положению значка на экране. Работает и в браузере, и на
/// телефоне; при листании обои стоят, а «стекло» едет по ним.
///
/// Материалы, кромка и анимации в pt и не масштабируются с экраном;
/// преломление масштабируется только с размером самого элемента (§15).
///
/// Преломление на кромке открытой панели (§2) — под ней весь размытый
/// экран, это только шейдер на Impeller; здесь его пока нет.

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

/// Закрытая папка на экране (§14): после размытия обоев σ 3,5.
const List<double> _folderIconGlass = [
  1.1378, -0.2614, -0.0264, 0, 26.8, //
  -0.0777, 0.9541, -0.0264, 0, 26.8, //
  -0.0777, -0.2614, 1.1891, 0, 26.8, //
  0, 0, 0, 1, 0, //
];

/// Размытие обоев под значком папки, pt (§14).
const double _folderIconSigma = 3.5;

/// Преломление значка папки при размере 63,33 pt (§14): макс. сдвиг и
/// ширина зоны у кромки.
const double _folderIconRefractS = 26;
const double _folderIconRefractD = 15;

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

/// Сигнал «значки сдвинулись» (листание страниц, отдаление экрана при
/// запуске) — стекло значков папок перерисовывает фон под новым местом.
final ValueNotifier<int> glassRepaint = ValueNotifier<int>(0);

/// Размытые обои (σ 3,5) картинкой размером с экран — фон для стекла
/// значков папок. Обои на главном экране растянуты на весь экран (cover)
/// и не двигаются, поэтому точка экрана = точка этой картинки.
class GlassWallpaper {
  GlassWallpaper._();

  static final GlassWallpaper instance = GlassWallpaper._();

  /// Готовая картинка (null — ещё не готова; тогда значок без преломления).
  final ValueNotifier<ui.Image?> image = ValueNotifier<ui.Image?>(null);

  ImageProvider? _provider;
  Size? _size;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  /// Подготовить картинку под эти обои и размер экрана (повторный вызов с
  /// теми же значениями ничего не делает).
  void ensure(ImageProvider provider, Size size, ImageConfiguration configuration) {
    if (provider == _provider && size == _size) return;
    _provider = provider;
    _size = size;
    // Вызывается из build — уведомлять слушателей можно только после кадра.
    final old = image.value;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (image.value == old) image.value = null;
      });
    }
    if (_listener != null) _stream?.removeListener(_listener!);
    if (size.isEmpty) return;
    final listener = ImageStreamListener(
      (info, _) => _render(info.image, provider, size),
      onError: (error, stack) {},
    );
    _stream = provider.resolve(configuration)..addListener(listener);
    _listener = listener;
  }

  Future<void> _render(ui.Image source, ImageProvider provider, Size size) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Offset.zero & size;
    canvas.saveLayer(
      rect,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: _folderIconSigma,
          sigmaY: _folderIconSigma,
          tileMode: TileMode.clamp,
        ),
    );
    paintImage(canvas: canvas, rect: rect, image: source, fit: BoxFit.cover, filterQuality: FilterQuality.medium);
    canvas.restore();
    final picture = recorder.endRecording();
    final result = await picture.toImage(size.width.ceil(), size.height.ceil());
    picture.dispose();
    if (provider == _provider && size == _size) {
      image.value = result;
    } else {
      result.dispose();
    }
  }
}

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
    this.refract = false,
  });

  final AppearanceData look;
  final HomeIcon folder;
  final double size;
  final double radius;

  /// Размывать то, что под папкой (на главном экране и в превью). В
  /// списках настроек на светлом фоне — просто полупрозрачный серый
  /// квадрат.
  final bool blur;

  /// Стекло с преломлением по обоям (только на главном экране; в превью
  /// настроек экран уменьшен — там обычное размытие).
  final bool refract;

  @override
  Widget build(BuildContext context) {
    final g = _miniGrid(size);
    final icons = look.folderIcons(folder).take(kMaxIconsPerFolder).toList();
    final shape = BorderRadius.circular(radius);
    final k = size / 63.33; // преломление — по размеру значка, не экрана

    return SizedBox(
      width: size,
      height: size,
      child: ClipRSuperellipse(
        borderRadius: shape,
        child: Stack(
          children: [
            Positioned.fill(
              child: !blur
                  ? const ColoredBox(color: Color(0x6E8E8E93))
                  : ValueListenableBuilder<ui.Image?>(
                      valueListenable: GlassWallpaper.instance.image,
                      builder: (context, wallpaper, _) => refract && wallpaper != null
                          ? _RefractedGlass(
                              image: wallpaper,
                              radius: radius,
                              shift: _folderIconRefractS * k,
                              depth: _folderIconRefractD * k,
                              matrix: _folderIconGlass,
                            )
                          : BackdropFilter(
                              filter: _material(_folderIconSigma, _folderIconGlass),
                              child: const SizedBox.expand(),
                            ),
                    ),
            ),
            if (blur) Positioned.fill(child: CustomPaint(painter: _IconRimPainter(radius: radius))),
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

/// Стекло значка папки с преломлением (§14): размытые обои под значком,
/// взятые по его ТЕКУЩЕМУ месту на экране, рисуются через сетку, у
/// кромки сдвинутую внутрь на S·(1 − d/D)², затем цветовая матрица.
class _RefractedGlass extends LeafRenderObjectWidget {
  const _RefractedGlass({
    required this.image,
    required this.radius,
    required this.shift,
    required this.depth,
    required this.matrix,
  });

  final ui.Image image;
  final double radius;
  final double shift;
  final double depth;
  final List<double> matrix;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRefractedGlass(this);

  @override
  void updateRenderObject(BuildContext context, _RenderRefractedGlass renderObject) => renderObject.config = this;
}

class _RenderRefractedGlass extends RenderBox {
  _RenderRefractedGlass(this._config);

  _RefractedGlass _config;
  set config(_RefractedGlass value) {
    _config = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    glassRepaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    glassRepaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final c = _config;
    // Где значок на экране сейчас (с учётом листания и отдаления).
    final origin = localToGlobal(Offset.zero);
    final corner = localToGlobal(Offset(size.width, size.height));
    final sx = (corner.dx - origin.dx) / size.width;
    final sy = (corner.dy - origin.dy) / size.height;

    final mesh = _refractionMesh(size, c.radius * 0.8, c.shift, c.depth);
    final positions = <Offset>[for (final p in mesh.local) offset + p];
    final texture = <Offset>[for (final p in mesh.sample) Offset(origin.dx + p.dx * sx, origin.dy + p.dy * sy)];

    final canvas = context.canvas;
    canvas.saveLayer(offset & size, Paint()..colorFilter = ColorFilter.matrix(c.matrix));
    canvas.drawVertices(
      ui.Vertices(ui.VertexMode.triangles, positions, textureCoordinates: texture, indices: mesh.indices),
      BlendMode.srcOver,
      Paint()
        ..shader = ImageShader(c.image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
            filterQuality: FilterQuality.low),
    );
    canvas.restore();
  }
}

/// Сетка преломления для прямоугольника [size] со скруглением [r]:
/// узлы гуще у кромки; для каждого узла — куда смотреть на фон (внутрь
/// вдоль нормали на S·(1 − d/D)², d — глубина от края).
({List<Offset> local, List<Offset> sample, List<int> indices}) _refractionMesh(
    Size size, double r, double shift, double depth) {
  List<double> ladder(double len) {
    final steps = [0.0, 0.06, 0.13, 0.22, 0.33, 0.47, 0.63, 0.8, 1.0];
    final edge = math.min(depth, len / 2);
    final values = <double>{
      for (final t in steps) t * edge,
      for (final t in steps) len - t * edge,
      len / 2,
    }.toList()
      ..sort();
    return values;
  }

  final xs = ladder(size.width);
  final ys = ladder(size.height);
  final half = Offset(size.width / 2, size.height / 2);
  final r0 = math.min(r, math.min(half.dx, half.dy));

  double sd(Offset c) {
    final qx = c.dx.abs() - half.dx + r0;
    final qy = c.dy.abs() - half.dy + r0;
    final outside = Offset(math.max(qx, 0), math.max(qy, 0)).distance;
    return outside + math.min(math.max(qx, qy), 0) - r0;
  }

  final local = <Offset>[];
  final sample = <Offset>[];
  for (final y in ys) {
    for (final x in xs) {
      final p = Offset(x, y);
      final c = p - half;
      final d = -sd(c);
      var q = p;
      if (d < depth) {
        const e = 0.5;
        final n = Offset(sd(c + const Offset(e, 0)) - sd(c - const Offset(e, 0)),
            sd(c + const Offset(0, e)) - sd(c - const Offset(0, e)));
        final len = n.distance;
        if (len > 0) {
          final m = math.pow(1 - math.max(d, 0) / depth, 2).toDouble();
          q = p - n / len * shift * m;
        }
      }
      local.add(p);
      sample.add(q);
    }
  }
  final cols = xs.length;
  final indices = <int>[];
  for (var j = 0; j < ys.length - 1; j++) {
    for (var i = 0; i < cols - 1; i++) {
      final a = j * cols + i, b = a + 1, c = a + cols, d = c + 1;
      indices.addAll([a, b, c, b, d, c]);
    }
  }
  return (local: local, sample: sample, indices: indices);
}

/// Для тестов: сдвиг выборки в узлах сетки преломления.
@visibleForTesting
List<({Offset at, double shift})> refractionShiftsForTest(Size size, double r, double shift, double depth) {
  final mesh = _refractionMesh(size, r, shift, depth);
  return [for (var i = 0; i < mesh.local.length; i++) (at: mesh.local[i], shift: (mesh.sample[i] - mesh.local[i]).distance)];
}

/// Кромка значка папки (§14): светлая линия ≈1 pt сверху и снизу (пик
/// +30…35 над серединой), к середине боков сходит на нет; тёмной боковой
/// линии почти нет.
class _IconRimPainter extends CustomPainter {
  const _IconRimPainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = ui.RSuperellipse.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.drawPath(
      Path()..addRSuperellipse(shape.deflate(0.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          const [Color(0x47FFFFFF), Color(0x14FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x14FFFFFF), Color(0x40FFFFFF)],
          const [0, 0.18, 0.4, 0.6, 0.82, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_IconRimPainter old) => old.radius != radius;
}

/// Кромка стекла в тёмной теме (§3): сверху и снизу светлая линия,
/// огибающая углы и сходящая на нет к середине боков; по бокам тёмная
/// волосяная; внутреннее свечение сверху и снизу.
class _RimPainter extends CustomPainter {
  const _RimPainter({required this.radius});

  final double radius;
  static const double strength = 1;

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
  bool shouldRepaint(_RimPainter old) => old.radius != radius;
}

/// Открыть папку: панель вырастает из значка (его положение — по [iconKey]).
Future<void> openFolder(BuildContext context, {required GlobalKey iconKey, required HomeIcon folder}) {
  final box = iconKey.currentContext?.findRenderObject() as RenderBox?;
  final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(context).push(FolderRoute(folder: folder, from: from));
}

/// Длительность открытия: пружина ω = 20 доходит до ~1,0 к 0,43 с.
const Duration _openDuration = Duration(milliseconds: 450);
/// Закрытие (§7.2a): линейный контроллер на 200 мс, кривые — только
/// внутри интервалов (см. [_closeFrame]).
const Duration _closeDuration = Duration(milliseconds: 200);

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

/// Закрытие (§7.2a): t — секунды от нажатия по фону. Иконки внутри
/// 20–110 мс, стекло 25–120 мс (гаснет 105–140), заголовок гаснет
/// 30–130, размытие фона уходит 70–170 мс радиусом.
@visibleForTesting
({double contentP, double glassP, double glass, double bg, double title}) folderCloseFrameForTest(double t) =>
    _closeFrame(t);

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
  final cs = m.contentWidth / m.geometry.size.width;
  return (
    panel: Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height / 2),
      width: m.folderPanelSize.width,
      height: m.folderPanelSize.height,
    ),
    scale: cs,
  );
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

    // Первая иконка панели: +26,33 / +26 от края панели (§5, по классу экрана).
    final firstIcon = m.folderFirstIcon;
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
    final pitchX = m.folderPitch.dx;
    final pitchY = m.folderPitch.dy;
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
