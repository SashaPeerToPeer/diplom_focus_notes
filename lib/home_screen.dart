import 'package:flutter/cupertino.dart';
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
  double _startX = 0;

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

  void nextPage() {
    _pageController.nextPage(duration: const Duration(milliseconds: 600), curve: Curves.ease);
  }

  void previousPage() {
    _pageController.previousPage(duration: const Duration(milliseconds: 600), curve: Curves.ease);
  }

  @override
  Widget build(BuildContext context) {
    // Системная кнопка «Назад» на Android не должна выкидывать из имитации.
    return PopScope(
      canPop: false,
      child: CupertinoPageScaffold(
        child: GestureDetector(
          onHorizontalDragStart: (details) => _startX = details.localPosition.dx,
          onHorizontalDragUpdate: (details) {
            final dx = details.localPosition.dx - _startX;
            if (dx > 0) {
              previousPage();
            } else if (dx < 0) {
              nextPage();
            }
          },
          child: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  image: DecorationImage(image: AssetImage(_background), fit: BoxFit.cover),
                ),
              ),
              const _Dock(),
              PageView(
                controller: _pageController,
                children: [
                  Page1(nextPage: nextPage),
                  Page2(nextPage: nextPage),
                  const Page3(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 9,
      right: 9,
      bottom: 9,
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (final path in _dockIcons)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Image.asset(path, width: 50, height: 50),
              ),
          ],
        ),
      ),
    );
  }
}

/// Размеры сетки, зависящие от экрана.
class _GridSizes {
  _GridSizes(Size screen)
      : iconSize = (screen.width / 13) * 2,
        spacing = (screen.width / 13) / 2,
        heightSpace = screen.height * 0.045,
        screenHeight = screen.height;

  final double iconSize;
  final double spacing;
  final double heightSpace;
  final double screenHeight;

  double get cellHeight => iconSize + heightSpace;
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
    final sizes = _GridSizes(MediaQuery.of(context).size);

    // Прозрачный цвет нужен: он делает всю страницу «попадаемой» для касаний.
    return ColoredBox(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(right: sizes.spacing, left: sizes.spacing, top: sizes.heightSpace),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4),
          itemCount: icons.length,
          itemBuilder: (context, index) => _buildItem(context, index, sizes),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int index, _GridSizes sizes) {
    final iconKey = GlobalKey();
    final icon = ClipRRect(
      key: iconKey,
      borderRadius: BorderRadius.circular(14),
      child: _PressDim(
        child: Image.asset(
          icons[index].asset,
          width: sizes.iconSize,
          height: sizes.iconSize,
          fit: BoxFit.cover,
        ),
      ),
    );

    return Center(
      child: SizedBox(
        width: (sizes.screenHeight - sizes.iconSize) / 4,
        height: sizes.cellHeight,
        child: Column(
          children: [
            wrapIcon(context, index, icon, iconKey, sizes.iconSize),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sizes.spacing),
              child: FittedBox(
                fit: BoxFit.none,
                child: Text(
                  icons[index].label,
                  style: const TextStyle(fontSize: 7, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Иконка темнеет, пока на неё нажат палец, как на домашнем экране iOS.
///
/// Слушает касания через [Listener], не участвуя в разборе жестов,
/// поэтому свайпы для ввода цифр работают как прежде.
class _PressDim extends StatefulWidget {
  const _PressDim({required this.child});

  final Widget child;

  @override
  State<_PressDim> createState() => _PressDimState();
}

class _PressDimState extends State<_PressDim> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                // Затемнение сразу, отпускание — плавно.
                duration: Duration(milliseconds: _pressed ? 0 : 200),
                opacity: _pressed ? 1 : 0,
                child: const ColoredBox(color: Color(0x73000000)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Первая страница: свайп с иконки задаёт первую цифру,
/// «Фото» открывает галерею, свайп вниз по верхней левой иконке — выход.
class Page1 extends BasePage {
  const Page1({super.key, required this.nextPage}) : super(icons: _page1Icons);

  final VoidCallback nextPage;

  @override
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize) {
    final isPhotos = icons[index].label == 'Фото';

    return GestureDetector(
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
      onHorizontalDragStart: (_) {
        first = index;
        nextPage();
      },
      onTap: () {
        if (!isPhotos) return;
        openFromIcon(
          context,
          iconKey: iconKey,
          iconSize: iconSize,
          iconAsset: icons[index].asset,
          child: const GalleryScreen(),
        );
      },
      child: icon,
    );
  }
}

/// Вторая страница: свайп с иконки задаёт вторую цифру.
class Page2 extends BasePage {
  const Page2({super.key, required this.nextPage}) : super(icons: _page2Icons);

  final VoidCallback nextPage;

  @override
  Widget wrapIcon(BuildContext context, int index, Widget icon, GlobalKey iconKey, double iconSize) {
    return GestureDetector(
      onHorizontalDragStart: (_) {
        second = index;
        nextPage();
      },
      child: icon,
    );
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
