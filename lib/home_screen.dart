import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'gallery_screen.dart';
import 'icon_scale_route.dart';
import 'notes_screen.dart';
import 'trick_logic.dart';
import 'welcome_screen.dart';

/// Иконки с подписями на домашнем экране.
typedef HomeIcon = ({String asset, String label});

const List<HomeIcon> _page1Icons = [
  (asset: 'assets/images1/weather.png', label: 'Погода'),
  (asset: 'assets/images1/find-my.png', label: 'Локатор'),
  (asset: 'assets/images1/my-shortcuts.png', label: 'Команди'),
  (asset: 'assets/images1/home.png', label: 'Дiм'),
  (asset: 'assets/images1/contacts.png', label: 'Контакти'),
  (asset: 'assets/images1/files.png', label: 'Файли'),
  (asset: 'assets/images1/translate.png', label: 'Переклад'),
  (asset: 'assets/images1/books.png', label: 'Книги'),
  (asset: 'assets/images1/facetime.png', label: 'FaceTime'),
  (asset: 'assets/images1/itunes.png', label: 'iTunes Store'),
  (asset: 'assets/images1/photo.png', label: 'Фото'),
  (asset: 'assets/images1/mail.png', label: 'Пошта'),
  (asset: 'assets/images1/measure.png', label: 'Рулетка'),
  (asset: 'assets/images1/reminders.png', label: 'Нагадування'),
  (asset: 'assets/images1/clock.png', label: 'Годинник'),
  (asset: 'assets/images1/apple-tv.png', label: 'TV'),
  (asset: 'assets/images1/podcasts.png', label: 'Подкасти'),
  (asset: 'assets/images1/app-store.png', label: 'App Store'),
  (asset: 'assets/images1/apple-map.png', label: 'Карти'),
  (asset: 'assets/images1/apple-music.png', label: 'Музика'),
  (asset: 'assets/images1/wallet.png', label: 'Wallet'),
  (asset: 'assets/images1/settings.png', label: 'Налаштування'),
  (asset: 'assets/images1/Gooogle_aut.png', label: 'Authenticator'),
  (asset: 'assets/images1/health.png', label: 'Health'),
];

const List<HomeIcon> _page2Icons = [
  (asset: 'assets/images2/instagram.png', label: 'Instagram'),
  (asset: 'assets/images2/vodafone.png', label: 'My Vodafone'),
  (asset: 'assets/images2/binance.png', label: 'Binance'),
  (asset: 'assets/images2/tiktok-app-icon.png', label: 'TikTok'),
  (asset: 'assets/images2/zen.png', label: 'ZEN.COM'),
  (asset: 'assets/images2/Bolt.png', label: 'Bolt'),
  (asset: 'assets/images2/discord-square-color-icon.png', label: 'Discord'),
  (asset: 'assets/images2/oshad.png', label: 'Ощад'),
  (asset: 'assets/images2/GJamboard.png', label: 'Jamboard'),
  (asset: 'assets/images2/googlesheets.png', label: 'Таблицi'),
  (asset: 'assets/images2/reddit.png', label: 'Reddit'),
  (asset: 'assets/images2/snapchat.png', label: 'Snapchat'),
  (asset: 'assets/images2/telega.png', label: 'Telegram'),
  (asset: 'assets/images2/diya.png', label: 'Дiя'),
  (asset: 'assets/images2/word.png', label: 'Word'),
  (asset: 'assets/images2/mono.png', label: 'monobank'),
  (asset: 'assets/images2/privat24.png', label: 'Privat24'),
  (asset: 'assets/images2/steam.png', label: 'Steam'),
  (asset: 'assets/images2/GClassRoom.png', label: 'Classroom'),
  (asset: 'assets/images2/viber.png', label: 'Viber'),
  (asset: 'assets/images2/zoom (1).png', label: 'Zoom'),
  (asset: 'assets/images2/spotyfi.webp', label: 'Spotify'),
  (asset: 'assets/images2/1inch.png', label: '1inch'),
  (asset: 'assets/images2/novaposhta.png', label: 'Нова Пошта'),
];

const List<HomeIcon> _page3Icons = [
  (asset: 'assets/images3/notes.png', label: 'Нотатки'),
];

const List<String> _dockIcons = [
  'assets/lowbarimages/phone.png',
  'assets/lowbarimages/safari.png',
  'assets/lowbarimages/ios-message.png',
  'assets/lowbarimages/camera.png',
];

const String _background = 'assets/background/background.jpg';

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
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _precacheImages() async {
    final paths = [
      _background,
      ..._dockIcons,
      for (final icon in [..._page1Icons, ..._page2Icons, ..._page3Icons]) icon.asset,
    ];
    for (final path in paths) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (e) {
        debugPrint('Ошибка предзагрузки изображения $path: $e');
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
      child: CupertinoPageScaffold(
        // Пока над экраном открывается приложение, он отдаляется,
        // размывается и темнеет — см. LaunchBackdrop.
        child: LaunchBackdropView(
          background: Container(
            decoration: const BoxDecoration(
              image: DecorationImage(image: AssetImage(_background), fit: BoxFit.cover),
            ),
          ),
          foreground: Stack(
            children: [
              const _Dock(),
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
                      Page1(onIconDown: (i, pointer) => _onIconDown(0, i, pointer)),
                      Page2(onIconDown: (i, pointer) => _onIconDown(1, i, pointer)),
                      const Page3(),
                    ],
                  ),
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Раскладка главного экрана под конкретный телефон.
///
/// Эталон — iPhone 414×896 pt, замеры с видео: иконка 63,6 pt; центры
/// колонок через 95,3 pt (левый край первой иконки 32,2); верх первого
/// ряда 71,3 = строка состояния 44 + 27,3; подпись 13 pt; док отступает
/// на 12,6 по бокам и на 13 снизу, высота ≈ 102, скругление ≈ 31, иконки
/// дока стоят под колонками сетки.
/// Шаг рядов 100 pt — стандартная сетка iPhone (на видео виден один ряд).
///
/// Под другие экраны: колонки расходятся по ширине, иконки и подписи
/// масштабируются, но не больше, чем позволяет высота; ряды не налезают
/// друг на друга; в широком окне сетка не шире 600 pt.
class HomeMetrics {
  HomeMetrics(Size screen, EdgeInsets padding)
      : width = screen.width,
        height = screen.height {
    contentWidth = math.min(width, maxContentWidth);
    final cs = contentWidth / 414;
    final sy = height / 896;
    scale = math.min(cs, sy * 1.08);
    iconSize = 63.6 * scale;
    labelSize = math.max(11.0, 13 * scale);
    labelGap = 8 * scale;
    labelHeight = labelSize * 1.25;
    columnPitch = 95.3 * cs;
    firstRowTop = padding.top + 27.3 * sy;
    rowPitch = math.max(100 * sy, iconSize + labelGap + labelHeight + 5 * scale);
    dockSide = (width - contentWidth) / 2 + 12.6 * cs;
    dockBottom = 13 * sy;
    dockHeight = iconSize + 2 * 19.5 * scale;
    dockRadius = 31 * scale;
  }

  static const double maxContentWidth = 600;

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

  /// Ширина подписи: колонка минус небольшой зазор до соседней.
  double get labelWidth => columnPitch - 4 * scale;

  double get dockTop => height - dockBottom - dockHeight;
}

class _Dock extends StatelessWidget {
  const _Dock();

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
          for (var col = 0; col < _dockIcons.length; col++)
            Positioned(
              left: m.columnCenter(col) - m.iconSize / 2,
              bottom: m.dockBottom + (m.dockHeight - m.iconSize) / 2,
              width: m.iconSize,
              height: m.iconSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(m.iconRadius),
                child: Image.asset(_dockIcons[col], fit: BoxFit.cover),
              ),
            ),
        ],
      ),
    );
  }
}

/// Страница иконок 4×N. Подклассы задают только жесты на иконке.
abstract class BasePage extends StatelessWidget {
  const BasePage({super.key, required this.icons});

  final List<HomeIcon> icons;

  /// Оборачивает иконку жестами страницы. [iconKey] стоит на самой иконке,
  /// по нему можно найти её позицию для перехода [IconScaleRoute].
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize);

  @override
  Widget build(BuildContext context) {
    final m = HomeMetrics(MediaQuery.sizeOf(context), MediaQuery.paddingOf(context));

    // Прозрачный цвет нужен: он делает всю страницу «попадаемой» для касаний.
    return ColoredBox(
      color: Colors.transparent,
      child: Stack(
        children: [
          for (var i = 0; i < icons.length; i++) _buildItem(context, i, m),
        ],
      ),
    );
  }

  Widget _buildItem(BuildContext context, int index, HomeMetrics m) {
    final iconKey = GlobalKey();
    final icon = ClipRRect(
      key: iconKey,
      borderRadius: BorderRadius.circular(m.iconRadius),
      child: Image.asset(
        icons[index].asset,
        width: m.iconSize,
        height: m.iconSize,
        fit: BoxFit.cover,
      ),
    );

    return Positioned(
      left: m.columnCenter(index % 4) - m.labelWidth / 2,
      top: m.rowTop(index ~/ 4),
      width: m.labelWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          wrapIcon(context, index, icon, iconKey, m.iconSize),
          SizedBox(height: m.labelGap),
          Text(
            icons[index].label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: m.labelSize,
              height: 1.25,
              letterSpacing: 0,
              color: Colors.white,
            ),
          ),
        ],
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

/// Первая страница: свайп, начатый с иконки, задаёт первую цифру,
/// «Фото» открывает галерею, свайп вниз по верхней левой иконке — выход.
class Page1 extends BasePage {
  const Page1({super.key, required this.onIconDown}) : super(icons: _page1Icons);

  final IconDownCallback onIconDown;

  @override
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize) {
    final isPhotos = icons[index].label == 'Фото';

    return _reportTouches(
      index,
      onIconDown,
      GestureDetector(
        // Выход из показа — только вертикальный свайп по верхней левой
        // иконке (индекс 0, вне блока цифр). На остальных иконках
        // диагональный свайп не может выкинуть на приветствие.
        onVerticalDragStart: index == 0
            ? (_) {
                // Убираем домашний экран из стека, чтобы экраны
                // не копились от показа к показу.
                Navigator.of(context).pushAndRemoveUntil(
                  CupertinoPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              }
            : null,
        onTap: isPhotos
            ? () => openFromIcon(
                  context,
                  iconKey: iconKey,
                  iconSize: iconSize,
                  iconAsset: icons[index].asset,
                  child: const GalleryScreen(),
                )
            : null,
        child: icon,
      ),
    );
  }
}

/// Вторая страница: свайп, начатый с иконки, задаёт вторую цифру.
class Page2 extends BasePage {
  const Page2({super.key, required this.onIconDown}) : super(icons: _page2Icons);

  final IconDownCallback onIconDown;

  @override
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize) {
    return _reportTouches(index, onIconDown, icon);
  }
}

/// Третья страница: «Нотатки» открывают заметки с подставленным предметом.
class Page3 extends BasePage {
  const Page3({super.key}) : super(icons: _page3Icons);

  @override
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize) {
    return GestureDetector(
      onTap: () {
        final noteNumber = calculateNoteNumber(first, second);
        // 0 — ни один свайп не попал в блок цифр: заметки не открываем.
        if (noteNumber <= 0) return;
        openFromIcon(
          context,
          iconKey: iconKey,
          iconSize: iconSize,
          iconAsset: icons[index].asset,
          child: NotesScreen(myList: createListOfLists(noteNumber)),
        );
      },
      child: icon,
    );
  }
}
