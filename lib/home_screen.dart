import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'appearance.dart';
import 'home_defaults.dart';
import 'home_folder.dart';
import 'icon_scale_route.dart';
import 'notes_screen.dart';
import 'trick_logic.dart';
import 'welcome_screen.dart';

/// Индексы иконок, с которых начат свайп на первой и второй странице.
/// Обнуляются при старте показа (см. WelcomeScreen).
int first = 0;
int second = 0;

/// Списки выбранных шаблонов с предметом под номером зрителя.
/// Порядок совпадает с AppSettings().selectedTemplates.
List<List<String>> createListOfLists(int noteNumber) {
  return AppSettings()
      .selectedTemplates
      .map((t) => forceItemIntoList(t.list, t.item, noteNumber))
      .toList();
}

/// Домашний экран: три страницы иконок, док и фон.
class MyPageView extends StatefulWidget {
  const MyPageView({super.key});

  @override
  State<MyPageView> createState() => _MyPageViewState();
}

class _MyPageViewState extends State<MyPageView> {
  final PageController _pageController = PageController();

  /// Иконка, на которую опустился палец: (страница, индекс, касание).
  /// Становится цифрой, если этот же жест сдвинет страницу.
  ({int page, int index, int pointer})? _touchedIcon;

  /// Номер последнего касания экрана (у каждого касания свой).
  int? _lastPointer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _precacheImages());
    // Значки сдвинулись — стекло папок берёт фон под новым местом.
    _pageController.addListener(_bumpGlass);
    launchBackdrop.addListener(_bumpGlass);
  }

  void _bumpGlass() => glassRepaint.value++;

  @override
  void dispose() {
    _pageController.removeListener(_bumpGlass);
    launchBackdrop.removeListener(_bumpGlass);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _precacheImages() async {
    final look = AppearanceStore.instance.value;
    final images = <ImageProvider>[
      look.wallpaperImage,
      look.photoWidgetImage,
      for (final group in kAllIconGroups)
        for (final icon in group) look.iconImage(icon),
    ];
    for (final image in images) {
      if (!mounted) return;
      try {
        await precacheImage(image, context);
      } catch (e) {
        debugPrint('Ошибка предзагрузки изображения $image: $e');
      }
    }
  }

  void _onIconDown(int page, int index, int pointer) =>
      _touchedIcon = (page: page, index: index, pointer: pointer);

  /// Страница сдвинулась: если жест начался с иконки страницы с цифрами,
  /// эта иконка и есть цифра. Направление не важно — повторный свайп
  /// просто перезаписывает цифру.
  ///
  /// - Смотрим на сдвиг, а не на начало листания: простое касание иконки
  ///   Flutter тоже начинает «листание» с нулевым сдвигом.
  /// - Сдвиг по инерции тоже считается: при резком рывке Flutter может
  ///   перелистнуть страницу почти без сдвигов «под пальцем».
  /// - Цифра берётся только из того же касания, что и сдвиг: тап по иконке,
  ///   а потом свайп с пустого места цифру не меняют.
  bool _onScroll(ScrollNotification n) {
    final touched = _touchedIcon;
    final moved = switch (n) {
      ScrollUpdateNotification() => (n.scrollDelta ?? 0) != 0,
      OverscrollNotification() => true,
      _ => false,
    };
    if (moved && touched != null && touched.pointer == _lastPointer) {
      if (touched.page == 0) first = touched.index;
      if (touched.page == 1) second = touched.index;
      _touchedIcon = null;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Системная кнопка «Назад» на Android не должна выкидывать из имитации.
    return PopScope(
      canPop: false,
      // Своё оформление из «Доп. настройки» (обои, фото, иконки) —
      // экран перерисовывается сразу после сохранения.
      child: ValueListenableBuilder<AppearanceData>(
        valueListenable: AppearanceStore.instance,
        builder: (context, look, _) {
        // Размытые обои для стекла значков папок (под этот экран и обои).
        GlassWallpaper.instance.ensure(look.wallpaperImage, MediaQuery.sizeOf(context), createLocalImageConfiguration(context));
        return CupertinoPageScaffold(
        // Пока над экраном открывается приложение, он отдаляется,
        // размывается и темнеет — см. LaunchBackdrop.
        child: LaunchBackdropView(
          background: Container(
            decoration: BoxDecoration(
              image: DecorationImage(image: look.wallpaperImage, fit: BoxFit.cover),
            ),
          ),
          foreground: Stack(
            children: [
              _Dock(look: look),
              NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: Listener(
                  onPointerDown: (e) => _lastPointer = e.pointer,
                  child: ScrollConfiguration(
                  // Листание мышью — для отладки в Chrome; на телефоне — пальцем.
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: PointerDeviceKind.values.toSet(),
                  ),
                  child: PageView(
                    controller: _pageController,
                    // Страница идёт за пальцем; на краях без пружины —
                    // за первой и последней страницей пустоты нет.
                    physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
                    children: [
                      Page1(look: look, onIconDown: (i, pointer) => _onIconDown(0, i, pointer)),
                      Page2(look: look, onIconDown: (i, pointer) => _onIconDown(1, i, pointer)),
                      Page3(look: look),
                    ],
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
    );
  }
}

/// Геометрия главного экрана и папки, снятая с реального iPhone этого
/// класса экрана (§15 docs/LIQUID_GLASS_SPEC.md). iOS раскладывает каждый класс
/// по-своему, поэтому точные значения хранятся таблицей, а не
/// получаются умножением. Пока снят только 390×844 (iPhone 14); для
/// остальных размеров берётся ближайший снятый класс и пересчитывается —
/// это приблизительно, точные значения добавятся по скриншотам с таких
/// телефонов (домашний экран и открытая папка).
@immutable
class ScreenClassGeometry {
  const ScreenClassGeometry({
    required this.size,
    required this.iconSize,
    required this.columnPitch,
    required this.rowPitch,
    required this.firstRowOffset,
    required this.labelSize,
    required this.labelGap,
    required this.dockSide,
    required this.dockBottom,
    required this.dockHeight,
    required this.dockRadius,
    required this.folderPanel,
    required this.folderFirstIcon,
    required this.folderPitch,
  });

  final Size size;
  final double iconSize;
  final double columnPitch;
  final double rowPitch;

  /// Верх первого ряда иконок ниже строки состояния.
  final double firstRowOffset;
  final double labelSize;
  final double labelGap;
  final double dockSide;
  final double dockBottom;
  final double dockHeight;
  final double dockRadius;
  final Size folderPanel;
  final Offset folderFirstIcon;
  final Offset folderPitch;

  /// Снятые классы экранов.
  static const List<ScreenClassGeometry> measured = [
    // iPhone 14 / 13 / 12: снимки экрана владельца.
    ScreenClassGeometry(
      size: Size(390, 844),
      iconSize: 63.35,
      columnPitch: 89.97,
      rowPitch: 97.66,
      firstRowOffset: 21.6,
      labelSize: 13,
      labelGap: 5.1,
      dockSide: 12.5,
      dockBottom: 12.5,
      dockHeight: 95.7,
      dockRadius: 32,
      folderPanel: Size(296.67, 346),
      folderFirstIcon: Offset(26.33, 26),
      folderPitch: Offset(89.7, 101.7),
    ),
  ];

  /// Ближайший снятый класс к экрану [screen] (по ширине, потом высоте).
  static ScreenClassGeometry nearest(Size screen) {
    var best = measured.first;
    var bestScore = double.infinity;
    for (final g in measured) {
      final score = (g.size.width - screen.width).abs() * 10 + (g.size.height - screen.height).abs();
      if (score < bestScore) {
        best = g;
        bestScore = score;
      }
    }
    return best;
  }
}

/// Раскладка главного экрана под конкретный телефон.
///
/// Эталон — снимки экрана iPhone 14 (390×844 pt): иконка 63,35 pt; центры
/// колонок через 90 pt; шаг рядов 97,66; верх первого ряда на 21,6 ниже
/// строки состояния (47); подпись 13 pt, верх букв на 9,9 ниже иконки;
/// виджет 2×2 — 161 pt (= шаг рядов + иконка), на 1,3 выше первого ряда;
/// док отступает на 12,5 по бокам и снизу, высота 95,7, скругление ≈ 32,
/// иконки дока стоят под колонками сетки.
///
/// Под другие экраны (как в iOS): колонки и ряды расходятся по размеру
/// экрана, а иконки и подписи почти не меняются — на iPhone XR (414×896)
/// иконка 63,6, на iPhone 14 — 63,35. Уменьшаются они только на узких и
/// низких экранах, где иначе не поместятся. В широком окне сетка не шире
/// 600 pt.
class HomeMetrics {
  HomeMetrics(Size screen, EdgeInsets padding)
      : width = screen.width,
        height = screen.height {
    contentWidth = math.min(width, maxContentWidth);
    final g = geometry = ScreenClassGeometry.nearest(Size(contentWidth, height));
    measured = (g.size.width - width).abs() <= 1 && (g.size.height - height).abs() <= 1;
    final cs = contentWidth / g.size.width;
    final sy = height / g.size.height;
    final fit = math.min(cs, sy * 1.08);
    // Больше эталона иконки растут едва заметно (414 pt → 63,6).
    scale = fit <= 1 ? fit : 1 + (fit - 1) * 0.06;
    iconSize = g.iconSize * scale;
    labelSize = math.max(11.0, g.labelSize * scale * labelFontFactor);
    labelGap = g.labelGap * scale;
    labelHeight = labelSize * 1.25;
    columnPitch = g.columnPitch * cs;
    firstRowTop = padding.top + g.firstRowOffset * sy;
    rowPitch = math.max(g.rowPitch * sy, iconSize + labelGap + labelHeight + 5 * scale);
    dockSide = (width - contentWidth) / 2 + g.dockSide * cs;
    dockBottom = g.dockBottom * sy;
    dockHeight = iconSize + (g.dockHeight - g.iconSize) * scale;
    dockRadius = g.dockRadius * scale;
    folderPanelSize = Size(g.folderPanel.width * cs, g.folderPanel.height * scale);
    folderFirstIcon = Offset(g.folderFirstIcon.dx * cs, g.folderFirstIcon.dy * scale);
    folderPitch = Offset(g.folderPitch.dx * cs, g.folderPitch.dy * scale);
  }

  /// Класс экрана, от которого взята геометрия.
  late final ScreenClassGeometry geometry;

  /// Геометрия снята именно с телефона этого размера (иначе — пересчёт от
  /// ближайшего снятого класса, приблизительно).
  late final bool measured;

  /// Открытая папка: размер панели, первая иконка от края панели, шаг сетки.
  late final Size folderPanelSize;
  late final Offset folderFirstIcon;
  late final Offset folderPitch;

  static const double maxContentWidth = 600;

  /// На iPhone подписи набраны шрифтом SF; везде, где Flutter рисует
  /// Roboto (Android, браузер), тот же текст при том же кегле на ≈ 8 %
  /// меньше. Замер на 390×844: «FaceTime» 13 pt Roboto — 55 pt в ширину и 9
  /// в высоту заглавных, на iPhone — 60,7 и 9,9. Поэтому вне iPhone кегль
  /// 14 вместо 13 — по виду как на iPhone.
  static double get labelFontFactor =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS ? 1.0 : 14 / 13;

  final double width;
  final double height;
  late final double contentWidth;
  late final double scale;
  late final double iconSize;
  late final double labelSize;
  late final double labelGap;
  late final double labelHeight;
  late final double columnPitch;
  late final double firstRowTop;
  late final double rowPitch;
  late final double dockSide;
  late final double dockBottom;
  late final double dockHeight;
  late final double dockRadius;

  /// Скругление иконки, как у iOS (≈ 22 % стороны).
  double get iconRadius => iconSize * 0.2237;

  double columnCenter(int col) => width / 2 + (col - 1.5) * columnPitch;
  double rowTop(int row) => firstRowTop + row * rowPitch;

  // Красный бейдж с числом (снимки iPhone 14): капсула высотой 25, с
  // одной цифрой — круг; по 7,6 по бокам от числа; цифры ≈ 16 pt; правый
  // край на 10,8 правее иконки, верх на 10,8 выше — длинное число растёт
  // влево.
  double get badgeHeight => 25.08 * scale;
  double get badgePadding => 7.6 * scale;
  double get badgeOffset => 10.8 * scale;
  // Вне iPhone (Roboto) цифры чуть выше и уже, чем в SF: 16,6 даёт ту же
  // высоту и почти ту же ширину числа, что на снимке.
  double get badgeFontSize => (labelFontFactor == 1 ? 16 : 16.6) * scale;

  /// Ширина подписи: колонка минус небольшой зазор до соседней.
  double get labelWidth => columnPitch - 4 * scale;

  double get dockTop => height - dockBottom - dockHeight;

  /// Квадратный виджет 2×2: от верха первого ряда до низа иконок второго
  /// (на эталоне 161 pt), чуть приподнят — см. [widgetLift].
  double get widgetSize => rowPitch + iconSize;

  /// Насколько виджет выше первого ряда иконок; его подпись стоит на одной
  /// линии с подписями второго ряда.
  double get widgetLift => 1.33 * scale;

  double get widgetRadius => widgetSize * 0.13;

  /// Центр виджета, который занимает колонки [firstCol] и [firstCol] + 1.
  double widgetCenterX(int firstCol) => (columnCenter(firstCol) + columnCenter(firstCol + 1)) / 2;
}

class _Dock extends StatelessWidget {
  const _Dock({required this.look});

  final AppearanceData look;

  @override
  Widget build(BuildContext context) {
    final m = HomeMetrics(MediaQuery.sizeOf(context), MediaQuery.paddingOf(context));
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned(
            left: m.dockSide,
            right: m.dockSide,
            bottom: m.dockBottom,
            height: m.dockHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(m.dockRadius),
              ),
            ),
          ),
          for (var col = 0; col < kDockIcons.length; col++)
            Positioned(
              left: m.columnCenter(col) - m.iconSize / 2,
              bottom: m.dockBottom + (m.dockHeight - m.iconSize) / 2,
              width: m.iconSize,
              height: m.iconSize,
              child: withBadge(
                ClipRRect(
                  borderRadius: BorderRadius.circular(m.iconRadius),
                  child: Image(image: look.iconImage(look.placed(kDockIcons[col])), fit: BoxFit.cover),
                ),
                look.badgeFor(look.placed(kDockIcons[col])),
                m,
              ),
            ),
        ],
      ),
    );
  }
}

/// Страница иконок 4×N. Подклассы задают только жесты на иконке.
abstract class BasePage extends StatelessWidget {
  const BasePage({super.key, required this.icons, required this.look, this.firstCell = 0});

  /// Иконки, которые стоят на странице, по порядку ячеек (уже с учётом
  /// расстановки из настроек).
  final List<HomeIcon> icons;

  /// Текущее оформление: свои картинки и подписи поверх значений по умолчанию.
  final AppearanceData look;

  /// Ячейка сетки (0–23), с которой начинаются иконки.
  final int firstCell;

  /// Иконка, которая стоит в ячейке [cell]. Цифра определяется по
  /// ячейке, а не по иконке.
  HomeIcon iconAt(int cell) => icons[cell - firstCell];

  /// Оборачивает иконку жестами страницы. [cell] — ячейка сетки (0–23):
  /// по ней определяется цифра. [iconKey] стоит на самой иконке, по нему
  /// можно найти её позицию для перехода [IconScaleRoute].
  Widget wrapIcon(BuildContext context, int cell, Widget icon, GlobalKey iconKey, double iconSize);

  /// Что ещё стоит на странице, кроме иконок (виджеты).
  List<Widget> buildExtras(BuildContext context, HomeMetrics m) => const [];

  @override
  Widget build(BuildContext context) {
    final m = HomeMetrics(MediaQuery.sizeOf(context), MediaQuery.paddingOf(context));

    // Прозрачный цвет нужен: он делает всю страницу «попадаемой» для касаний.
    return ColoredBox(
      color: Colors.transparent,
      child: Stack(
        children: [
          ...buildExtras(context, m),
          for (var i = 0; i < icons.length; i++) _buildItem(context, firstCell + i, m),
        ],
      ),
    );
  }

  Widget _buildItem(BuildContext context, int cell, HomeMetrics m) {
    final iconKey = GlobalKey();
    final item = iconAt(cell);
    // Папка открывается нажатием; свайп с неё, как с иконки, даёт цифру ячейки.
    final Widget icon = look.isFolder(item)
        ? GestureDetector(
            key: iconKey,
            onTap: () => openFolder(context, iconKey: iconKey, folder: item),
            child: FolderIcon(look: look, folder: item, size: m.iconSize, radius: m.iconRadius, refract: true),
          )
        : ClipRRect(
            key: iconKey,
            borderRadius: BorderRadius.circular(m.iconRadius),
            child: Image(
              image: look.iconImage(item),
              width: m.iconSize,
              height: m.iconSize,
              fit: BoxFit.cover,
            ),
          );

    final column = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        wrapIcon(context, cell, withBadge(icon, look.badgeFor(item), m), iconKey, m.iconSize),
        SizedBox(height: m.labelGap),
        _HomeLabel(look.iconLabel(item), m),
      ],
    );
    return Positioned(
      left: m.columnCenter(cell % 4) - m.labelWidth / 2,
      top: m.rowTop(cell ~/ 4),
      width: m.labelWidth,
      // Пока папка открыта, её значок с подписью и бейджем скрыт (как в iOS).
      child: look.isFolder(item)
          ? ValueListenableBuilder<String?>(
              valueListenable: openFolderId,
              builder: (_, open, child) => Opacity(opacity: open == item.id ? 0 : 1, child: child),
              child: column,
            )
          : column,
    );
  }
}

/// Иконка с красным бейджем в правом верхнем углу (без бейджа, если
/// [count] — null). Бейдж выступает за иконку, как в iOS.
Widget withBadge(Widget icon, int? count, HomeMetrics m) {
  if (count == null) return icon;
  return Stack(
    clipBehavior: Clip.none,
    children: [
      icon,
      Positioned(right: -m.badgeOffset, top: -m.badgeOffset, child: HomeBadge(count: count, m: m)),
    ],
  );
}

/// Красный бейдж с числом, как на iPhone: круг для одной цифры, капсула
/// для длинных чисел; 10 000 и больше — с пробелом между тысячами.
class HomeBadge extends StatelessWidget {
  const HomeBadge({super.key, required this.count, required this.m});

  final int count;
  final HomeMetrics m;

  @override
  Widget build(BuildContext context) {
    final h = m.badgeHeight;
    return Container(
      key: ValueKey('badge-$count'),
      height: h,
      constraints: BoxConstraints(minWidth: h),
      padding: EdgeInsets.symmetric(horizontal: m.badgePadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFFFF3B30), borderRadius: BorderRadius.circular(h / 2)),
      child: Text(
        formatBadge(count),
        maxLines: 1,
        style: TextStyle(
          fontSize: m.badgeFontSize,
          height: 1,
          letterSpacing: 0,
          fontWeight: FontWeight.w400,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Подпись под иконкой или виджетом.
class _HomeLabel extends StatelessWidget {
  const _HomeLabel(this.text, this.m);

  final String text;
  final HomeMetrics m;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: m.labelSize, height: 1.25, letterSpacing: 0, color: Colors.white),
    );
  }
}

/// Виджет 2×2 с подписью, занимает колонки [firstCol] и [firstCol] + 1
/// в первых двух рядах.
class _HomeWidgetSlot extends StatelessWidget {
  const _HomeWidgetSlot({required this.m, required this.firstCol, required this.label, required this.child});

  final HomeMetrics m;
  final int firstCol;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = math.max(m.widgetSize, m.labelWidth * 2);
    return Positioned(
      left: m.widgetCenterX(firstCol) - width / 2,
      top: m.rowTop(0) - m.widgetLift,
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(dimension: m.widgetSize, child: child),
          SizedBox(height: m.labelGap + m.widgetLift),
          _HomeLabel(label, m),
        ],
      ),
    );
  }
}

/// Виджет «Погода» в состоянии «нет данных», как на iPhone со скриншота:
/// синий градиент и надпись «Информация о погоде недоступна».
class HomeWeatherWidget extends StatelessWidget {
  const HomeWeatherWidget({super.key, required this.m});

  final HomeMetrics m;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(m.widgetRadius),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A3D7F), Color(0xFF4377B0)],
          ),
        ),
        child: Center(
          child: Text(
            // Переносы как в iOS на этом размере виджета.
            'Инфор-\nмация\nо погоде\nнедосту...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: m.widgetSize * 0.11,
              height: 1.2,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFB1D3F8),
            ),
          ),
        ),
      ),
    );
  }
}

/// Палец опустился на иконку: (индекс иконки, номер касания).
typedef IconDownCallback = void Function(int index, int pointer);

/// Сообщает, что палец опустился на иконку.
/// [Listener] не участвует в разборе жестов, поэтому листанию не мешает.
Widget _reportTouches(int index, IconDownCallback onDown, Widget child) {
  return Listener(
    onPointerDown: (e) => onDown(index, e.pointer),
    child: child,
  );
}

/// Первая страница: сверху виджеты «Погода» и «Фото», ниже иконки.
/// Свайп, начатый с иконки, задаёт первую цифру; свайп вниз по верхнему
/// левому элементу (виджет «Погода») — выход из показа. Тап по «Фото»
/// ничего не открывает: галерея пока заглушка (см. gallery_screen.dart).
class Page1 extends BasePage {
  Page1({super.key, required super.look, required this.onIconDown})
      : super(icons: look.placedAll(kPage1Icons), firstCell: kPage1FirstCell);

  final IconDownCallback onIconDown;

  void _exitToWelcome(BuildContext context) {
    // Убираем домашний экран из стека, чтобы экраны не копились
    // от показа к показу.
    Navigator.of(context).pushAndRemoveUntil(
      CupertinoPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  List<Widget> buildExtras(BuildContext context, HomeMetrics m) {
    return [
      _HomeWidgetSlot(
        m: m,
        firstCol: 0,
        label: 'Погода',
        // Выход из показа — только вертикальный свайп по верхнему левому
        // элементу (вне блока цифр).
        child: GestureDetector(
          onVerticalDragStart: (_) => _exitToWelcome(context),
          child: HomeWeatherWidget(m: m),
        ),
      ),
      _HomeWidgetSlot(
        m: m,
        firstCol: 2,
        label: 'Фото',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(m.widgetRadius),
          child: Image(image: look.photoWidgetImage, fit: BoxFit.cover),
        ),
      ),
    ];
  }

  @override
  Widget wrapIcon(BuildContext context, int cell, Widget icon, GlobalKey iconKey, double iconSize) {
    return _reportTouches(cell, onIconDown, icon);
  }
}

/// Вторая страница: свайп, начатый с иконки, задаёт вторую цифру.
class Page2 extends BasePage {
  Page2({super.key, required super.look, required this.onIconDown})
      : super(icons: look.placedAll(kPage2Icons));

  final IconDownCallback onIconDown;

  @override
  Widget wrapIcon(BuildContext context, int cell, Widget icon, GlobalKey iconKey, double iconSize) {
    return _reportTouches(cell, onIconDown, icon);
  }
}

/// Третья страница: иконки из настроек. Заметки с подставленным
/// предметом открывают только «Нотатки» — в какой бы ячейке они ни стояли;
/// остальные иконки — декорация.
class Page3 extends BasePage {
  Page3({super.key, required super.look}) : super(icons: look.page3Icons);

  @override
  Widget wrapIcon(BuildContext context, int cell, Widget icon, GlobalKey iconKey, double iconSize) {
    if (iconAt(cell).id != kNotesIconId) return icon;
    return GestureDetector(
      onTap: () {
        final noteNumber = calculateNoteNumber(first, second);
        // 0 — ни один свайп не попал в блок цифр: заметки не открываем.
        if (noteNumber <= 0) return;
        openFromIcon(
          context,
          iconKey: iconKey,
          iconSize: iconSize,
          iconImage: look.iconImage(iconAt(cell)),
          child: NotesScreen(myList: createListOfLists(noteNumber)),
        );
      },
      child: icon,
    );
  }
}
