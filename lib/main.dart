import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'dart:ui' show lerpDouble, ImageFilter;
import 'app_settings.dart'; //страница налаштувань
import 'notes_screen.dart'; // панель нотаток
import 'dart:math' as math;
import 'settings_screen.dart';
import 'lock_screen.dart';
import 'gallery_screen.dart';




// ============================================================================
// КАСТОМНЫЙ ПЕРЕХОД: Иконка «Заметок» увеличивается и превращается в экран заметок
// ============================================================================
//
// ОСНОВНЫЕ ПАРАМЕТРЫ ДЛЯ ИЗМЕНЕНИЯ:
//
// 1. РАЗМЕР И ФОРМА КАРТОЧКИ:
//    - Сейчас: Transform.scale (пропорциональное увеличение)
//    - Альтернатива: SizedBox с width/height (растягивание от квадрата к прямоугольнику)
//    - Где менять: строки 130-140 (Transform.scale или SizedBox)
//
// 2. МОРФ ИКОНКИ → ЗАМЕТКИ:
//    - contentT: контролирует переход от иконки к контенту заметок
//    - Начало появления заметок: ((t - 0.2) / 0.8) - изменить 0.2 на другое значение
//    - Где менять: строка 95-97
//
// 3. СКРУГЛЕНИЕ УГЛОВ:
//    - Начальный радиус: 14 (строка 108) - увеличить для большего скругления
//    - Конечный радиус: 0 (строка 108) - всегда 0 для полноэкранного вида
//    - Кривая изменения: contentT (строка 108) - можно заменить на t для независимого изменения
//
// 4. СКОРОСТЬ И КРИВЫЕ АНИМАЦИИ:
//    - Длительность: transitionDuration (строка 24) - увеличить для медленнее
//    - Кривая основной анимации: Curves.easeInOutCubic (строка 36) - см. документацию ниже
//    - Кривая размытия: Curves.easeInOutCubic (строка 43) - можно изменить
//
// 5. РАЗМЫТИЕ ФОНА:
//    - Интенсивность: sigmaX/sigmaY = 20 (строка 57) - увеличить для сильнее размытие
//    - Затемнение: 0.15 (строка 60) - увеличить для темнее фон
//
// ============================================================================

import 'dart:ui' show lerpDouble, ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';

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
                  child: Container(color: Colors.black.withOpacity(0.18 * v)),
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

              final left = (leftRaw.clamp(0.0, maxLeft)) as double;
              final top  = (topRaw.clamp(0.0, maxTop)) as double;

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Шаблоны должны быть загружены до первого показа, иначе на холодном
  // старте createListOfLists() видит пустой список и заметки выходят пустыми.
  try {
    await AppSettings().ensureLoaded();
  } catch (e) {
    debugPrint('Не удалось загрузить настройки: $e');
  }
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.top]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));

    return Theme(
      data: ThemeData(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
      ),
      child: CupertinoTheme(
        data: CupertinoThemeData(
          primaryColor: CupertinoColors.systemBlue,
          scaffoldBackgroundColor: CupertinoColors.systemBackground,
          barBackgroundColor: CupertinoColors.systemBackground,
          textTheme: CupertinoTextThemeData(
            navTitleTextStyle: const TextStyle(
              inherit: false,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: Color(0xff000000),
            ),
            navLargeTitleTextStyle: const TextStyle(
              inherit: false,
              fontSize: 40,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.37,
              color: Color(0xff000000),
            ),
            navActionTextStyle: TextStyle(
              inherit: false,
              fontSize: 17,
              color: CupertinoColors.systemBlue,
            ),
          ),
        ),
        child: CupertinoApp(
          theme: const CupertinoThemeData(
            primaryColor: CupertinoColors.systemBlue,
            scaffoldBackgroundColor: CupertinoColors.systemBackground,
          ),
          home: WelcomeScreen(),
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CupertinoButton.filled(
                onPressed: () {
                  // Новый показ: забываем цифры, введённые в прошлый раз.
                  first = 0;
                  second = 0;
                  Navigator.of(context).pushReplacement(
                    CupertinoPageRoute(
                      builder: (context) => LockScreen(next: MyPageView()),
                    ),
                  );
                },
                child: Text("Почати показ"),
              ),
              SizedBox(height: 16),
              CupertinoButton(
                onPressed: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (context) => SettingsScreen(),
                    ),
                  );
                },
                child: Text("Налаштування"),
              ),
              SizedBox(height: 16),
              CupertinoButton(
                onPressed: () {
                  SystemNavigator.pop();
                },
                child: Text("Вихід"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MyPageView extends StatefulWidget {
  @override
  _MyPageViewState createState() => _MyPageViewState();
}

class _MyPageViewState extends State<MyPageView> {
  PageController _pageController = PageController(initialPage: 0);
  double _startX = 0;
  double _startY = 0;
  bool showBottomPanel = true; // Змінна для показу/приховування нижньої панелі

  void _updateShowBottomPanel(bool show) {
    setState(() {
      showBottomPanel = show;
    });
  } //можливість приховати нижню панель

  List<String> imagePaths = [
    'assets/lowbarimages/phone.png',
    'assets/lowbarimages/safari.png',
    'assets/lowbarimages/ios-message.png',
    'assets/lowbarimages/camera.png',
  ];

  // Собираем все пути к изображениям для предзагрузки
  List<String> _getAllImagePaths() {
    List<String> allPaths = [
      'assets/background/background.jpg',
      ...imagePaths,
    ];

    // Добавляем изображения из всех страниц
    allPaths.addAll(Page1._staticImagePaths.map((item) => item[0]));
    allPaths.addAll(Page2._staticImagePaths.map((item) => item[0]));
    allPaths.addAll(Page3._staticImagePaths.map((item) => item[0]));

    return allPaths;
  }

  @override
  void initState() {
    super.initState();
    // Предзагрузка всех изображений
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _precacheImages(context);
    });
  }

  Future<void> _precacheImages(BuildContext context) async {
    final imagePaths = _getAllImagePaths();
    for (String path in imagePaths) {
      try {
        await precacheImage(AssetImage(path), context);
      } catch (e) {
        print('Ошибка предзагрузки изображения $path: $e');
      }
    }
  }

  void nextPage() {
    _pageController.nextPage(duration: Duration(milliseconds: 600), curve: Curves.ease);
  }

  void previousPage() {
    _pageController.previousPage(duration: Duration(milliseconds: 600), curve: Curves.ease);
  }

  Widget build(BuildContext context) {
    // Системная кнопка «Назад» на Android не должна выкидывать из имитации.
    return PopScope(
      canPop: false,
      child: CupertinoPageScaffold(
      child: GestureDetector(
          onHorizontalDragStart: (details) {
            _startX = details.localPosition.dx;
            _startY = details.localPosition.dy;
          },
          onHorizontalDragUpdate: (details) {
            double dx = details.localPosition.dx - _startX;

            if (dx > 0) {
              previousPage();
            } else if (dx < 0) {
              nextPage();
            }
          },
          child: Stack(
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/background/background.jpg'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              if (showBottomPanel) // Перевірка, показувати чи ні нижню панель
                Positioned(
                  left: 9,
                  right: 9,
                  bottom: 9,
                  child: Container(
                    height: 70.0,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(25.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(4, (index) {
                        return GestureDetector(
                          onTap: () {
                            print("Нажал кнопку с нижней панели $index");
                            // Обробник натискання елемент нижньої панелі
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Padding(
                                padding: EdgeInsets.all(8.0),
                                child: Image.asset(
                                  imagePaths[index],
                                  width: 50.0,
                                  height: 50.0,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              PageView(
                controller: _pageController,
                children: <Widget>[
                  Page1(
                    nextPage: nextPage,
                    previousPage: previousPage,
                    updateShowBottomPanel: _updateShowBottomPanel,
                  ),
                  Page2(
                    nextPage: nextPage,
                    previousPage: previousPage,
                    updateShowBottomPanel: _updateShowBottomPanel,
                  ),
                  Page3(
                    nextPage: nextPage,
                    previousPage: previousPage,
                    updateShowBottomPanel: _updateShowBottomPanel,
                  ),
                ],
              ),
            ],
          ),
      ),
      ),
    );
  }
}

int first = 0;
int second = 0;

int calculateNoteNumber(int firstIndex, int secondIndex) {
  int? OneIndex;
  int? TwoIndex;
  int? finalIndex = 0;

  // Обробка першого індексу
  switch (firstIndex) {
    case 13:
    case 14:
    case 15:
      OneIndex = firstIndex - 12;
      break;
    case 17:
    case 18:
    case 19:
      OneIndex = firstIndex - 13;
      break;
    case 21:
    case 22:
    case 23:
      OneIndex = firstIndex - 14;
      break;
    default:
      OneIndex  = -1;
  }

  // Обробка 2 індексу
  switch (secondIndex) {
    case 9:
      TwoIndex = 0;
      break;
    case 13:
    case 14:
    case 15:
      TwoIndex = secondIndex - 12;
      break;
    case 17:
    case 18:
    case 19:
      TwoIndex = secondIndex - 13;
      break;
    case 21:
    case 22:
    case 23:
      TwoIndex = secondIndex - 14;
      break;
    default:
      TwoIndex = -1;
  }

  String OneString = OneIndex.toString();
  String TwoString = TwoIndex.toString();

  if (OneIndex > 0 && TwoIndex >= 0 ){
    String resultString = OneString + TwoString;
    int? finalIndex = int.tryParse(resultString);
    if (finalIndex != null) {
      return(finalIndex);
    } else {
      finalIndex = 0;
    }

  } else if (OneIndex < 0 && TwoIndex> 0 ){
    return TwoIndex;

  }


  return finalIndex;
} //обробляємо індекси іконок

List<List<String>> createListOfLists(int noteNumber) {
  List<List<String>> listOfLists = []; // Створюємо пустий список для зберігання інших списків

  AppSettings appSettings = AppSettings();
  appSettings.selectedTemplates.forEach((template) {
    List<String> newList = [];
    newList.addAll(template.list);
    if (newList.isEmpty) {
      // Пустой список: подставлять некуда, но индексы должны совпадать
      // с selectedTemplates, поэтому добавляем пустой список.
      listOfLists.add(newList);
    } else if (newList.length >= noteNumber) {
      newList[noteNumber - 1] = template.item; //Заміна у списку предмета за індексом
      listOfLists.add(newList);
    } else {
      newList[newList.length - 1] = template.item; //Додавання до кінця списку у разі перевищення індексу
      listOfLists.add(newList);
    }
  });
  print(listOfLists);

  return listOfLists;
}

// Базовый класс для общих методов страниц
abstract class BasePage extends StatelessWidget {
  final Function nextPage;
  final Function previousPage;
  final Function updateShowBottomPanel;
  final List<List<String>> imagePaths;

  BasePage({
    required this.nextPage,
    required this.previousPage,
    required this.updateShowBottomPanel,
    required this.imagePaths,
  });

  // Общий метод для вычисления размеров
  Map<String, double> _calculateSizes(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    double screenHeight = MediaQuery.of(context).size.height;
    double iconSize = (screenWidth / 13) * 2;
    double spacing = (screenWidth / 13) / 2;
    double HeightSpace = screenHeight * 0.045;
    double Razmer = iconSize + HeightSpace;

    return {
      'iconSize': iconSize,
      'spacing': spacing,
      'HeightSpace': HeightSpace,
      'Razmer': Razmer,
      'screenHeight': screenHeight,
    };
  }

  // Общий метод для построения элемента GridView
  Widget _buildGridItem(BuildContext context, int index, Map<String, double> sizes, Widget? customGestureChild) {
    return Center(
      child: Container(
        width: (sizes['screenHeight']! - sizes['iconSize']!) / 4,
        height: sizes['Razmer']!,
        child: Column(
          children: [
            customGestureChild ?? _buildDefaultGestureDetector(context, index, sizes),
            Padding(
              padding: EdgeInsets.only(left: sizes['spacing']!, right: sizes['spacing']!),
              child: FittedBox(
                fit: BoxFit.none,
                child: Text(
                  imagePaths[index][1],
                  style: TextStyle(fontSize: 7, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Метод по умолчанию для GestureDetector (переопределяется в дочерних классах)
  Widget _buildDefaultGestureDetector(BuildContext context, int index, Map<String, double> sizes) {
    return GestureDetector(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.asset(
          imagePaths[index][0],
          width: sizes['iconSize']!,
          height: sizes['iconSize']!,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = _calculateSizes(context);

    return Container(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(
          right: sizes['spacing']!,
          left: sizes['spacing']!,
          top: sizes['HeightSpace']!,
        ),
        child: GridView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
          ),
          itemCount: imagePaths.length,
          itemBuilder: (context, index) => _buildGridItem(context, index, sizes, null),
        ),
      ),
    );
  }
}

class Page1 extends BasePage {
  static final List<List<String>> _staticImagePaths = [
    ['assets/images1/weather.png', 'Погода'],
    ['assets/images1/find-my.png', 'Локатор'],
    ['assets/images1/my-shortcuts.png', 'Команди'],
    ['assets/images1/home.png', 'Дiм'],
    ['assets/images1/contacts.png', 'Контакти'],
    ['assets/images1/files.png', 'Файли'],
    ['assets/images1/translate.png', 'Переклад'],
    ['assets/images1/books.png', 'Книги'],
    ['assets/images1/facetime.png', 'FaceTime'],
    ['assets/images1/itunes.png', 'iTunes Store'],
    ['assets/images1/photo.png', 'Фото'],
    ['assets/images1/mail.png', 'Пошта'],
    ['assets/images1/measure.png', 'Рулетка'],
    ['assets/images1/reminders.png', 'Нагадування'],
    ['assets/images1/clock.png', 'Годинник'],
    ['assets/images1/apple-tv.png', 'TV'],
    ['assets/images1/podcasts.png', 'Подкасти'],
    ['assets/images1/app-store.png', 'App Store'],
    ['assets/images1/apple-map.png', 'Карти'],
    ['assets/images1/apple-music.png', 'Музика'],
    ['assets/images1/wallet.png', 'Wallet'],
    ['assets/images1/settings.png', 'Налаштування'],
    ['assets/images1/Gooogle_aut.png', 'Authenticator'],
    ['assets/images1/health.png', 'Health'],
  ];

  Page1({required Function nextPage, required Function previousPage, required Function updateShowBottomPanel})
      : super(
          nextPage: nextPage,
          previousPage: previousPage,
          updateShowBottomPanel: updateShowBottomPanel,
          imagePaths: _staticImagePaths,
        );

  @override
  Widget _buildGridItem(BuildContext context, int index, Map<String, double> sizes, Widget? customGestureChild) {
    // Надёжнее чем index: вдруг порядок иконок изменится
    final bool isPhotos = (imagePaths[index][1] == 'Фото');

    // Нужен для вычисления позиции иконки (для IconScaleRoute)
    final iconKey = GlobalKey();

    Widget icon = ClipRRect(
      key: iconKey,
      borderRadius: BorderRadius.circular(14),
      child: Image.asset(
        imagePaths[index][0],
        width: sizes['iconSize']!,
        height: sizes['iconSize']!,
        fit: BoxFit.cover,
      ),
    );

    return Center(
      child: Container(
        width: (sizes['screenHeight']! - sizes['iconSize']!) / 4,
        height: sizes['Razmer']!,
        child: Column(
          children: [
            GestureDetector(
              // Выход из показа — только вертикальный свайп по верхней левой
              // иконке (индекс 0, вне блока цифр). На остальных иконках
              // диагональный свайп больше не может выкинуть на приветствие.
              onVerticalDragStart: index == 0
                  ? (details) {
                      // Убираем домашний экран из стека, чтобы экраны
                      // не копились от показа к показу.
                      Navigator.of(context).pushAndRemoveUntil(
                        CupertinoPageRoute(builder: (context) => WelcomeScreen()),
                        (route) => false,
                      );
                    }
                  : null,
              onHorizontalDragStart: (details) {
                first = index;
                nextPage();
              },
              onTap: () {
                if (!isPhotos) return;

                final RenderBox? renderBox = iconKey.currentContext?.findRenderObject() as RenderBox?;
                if (renderBox != null) {
                  final position = renderBox.localToGlobal(Offset.zero);
                  final size = renderBox.size;
                  final iconCenter = Offset(
                    position.dx + size.width / 2,
                    position.dy + size.height / 2,
                  );

                  Navigator.of(context).push(
                    IconScaleRoute(
                      startPosition: iconCenter,
                      startSize: sizes['iconSize']!,
                      iconAsset: imagePaths[index][0],
                      child: const GalleryScreen(),
                    ),
                  );
                } else {
                  // fallback если не смогли получить позицию
                  Navigator.of(context).push(
                    CupertinoPageRoute(builder: (_) => const GalleryScreen()),
                  );
                }
              },
              child: icon,
            ),
            Padding(
              padding: EdgeInsets.only(left: sizes['spacing']!, right: sizes['spacing']!),
              child: FittedBox(
                fit: BoxFit.none,
                child: Text(
                  imagePaths[index][1],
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

class Page2 extends BasePage {
  static final List<List<String>> _staticImagePaths = [
    ['assets/images2/instagram.png', 'Instagram'],
    ['assets/images2/vodafone.png', 'My Vodafone'],
    ['assets/images2/binance.png', 'Binance'],
    ['assets/images2/tiktok-app-icon.png', 'TikTok'],
    ['assets/images2/zen.png', 'ZEN.COM'],
    ['assets/images2/Bolt.png', 'Bolt'],
    ['assets/images2/discord-square-color-icon.png', 'Discord'],
    ['assets/images2/oshad.png', 'Ощад'],
    ['assets/images2/GJamboard.png', 'Jamboard'],
    ['assets/images2/googlesheets.png', 'Таблицi'],
    ['assets/images2/reddit.png', 'Reddit'],
    ['assets/images2/snapchat.png', 'Snapchat'],
    ['assets/images2/telega.png', 'Telegram'],
    ['assets/images2/diya.png', 'Дiя'],
    ['assets/images2/word.png', 'Word'],
    ['assets/images2/mono.png', 'monobank'],
    ['assets/images2/privat24.png', 'Privat24'],
    ['assets/images2/steam.png', 'Steam'],
    ['assets/images2/GClassRoom.png', 'Classroom'],
    ['assets/images2/viber.png', 'Viber'],
    ['assets/images2/zoom (1).png', 'Zoom'],
    ['assets/images2/spotyfi.webp', 'Bolt'],
    ['assets/images2/1inch.png', '1inch'],
    ['assets/images2/novaposhta.png', 'Нова Пошта'],
  ];

  Page2({required Function nextPage, required Function previousPage, required Function updateShowBottomPanel})
      : super(
          nextPage: nextPage,
          previousPage: previousPage,
          updateShowBottomPanel: updateShowBottomPanel,
          imagePaths: _staticImagePaths,
        );

  @override
  Widget _buildGridItem(BuildContext context, int index, Map<String, double> sizes, Widget? customGestureChild) {
    return Center(
      child: Container(
        width: (sizes['screenHeight']! - sizes['iconSize']!) / 4,
        height: sizes['Razmer']!,
        child: Column(
          children: [
            GestureDetector(
              onHorizontalDragStart: (details) {
                second = index;
                nextPage();
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14.0),
                child: Image.asset(
                  imagePaths[index][0],
                  width: sizes['iconSize']!,
                  height: sizes['iconSize']!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: sizes['spacing']!, right: sizes['spacing']!),
              child: FittedBox(
                fit: BoxFit.none,
                child: Text(
                  imagePaths[index][1],
                  style: TextStyle(fontSize: 7, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Page3 extends BasePage {
  static final List<List<String>> _staticImagePaths = [
    ['assets/images3/notes.png', 'Нотатки'],
    // Додати інші іконки тут
  ];

  Page3({required Function nextPage, required Function previousPage, required Function updateShowBottomPanel})
      : super(
          nextPage: nextPage,
          previousPage: previousPage,
          updateShowBottomPanel: updateShowBottomPanel,
          imagePaths: _staticImagePaths,
        );

  @override
  Widget _buildGridItem(BuildContext context, int index, Map<String, double> sizes, Widget? customGestureChild) {
    return Center(
      child: Container(
        width: (sizes['screenHeight']! - sizes['iconSize']!) / 4,
        height: sizes['Razmer']!,
        child: Column(
          children: [
            Builder(
              builder: (context) {
                final iconKey = GlobalKey();
                return GestureDetector(
                  onTap: () {
                    final int noteNumber = calculateNoteNumber(first, second);
                    // 0 — ни один свайп не попал в блок цифр: заметки не открываем.
                    if (noteNumber > 0) {
                      List<List<String>> listOfLists = createListOfLists(noteNumber);

                      // Получаем позицию иконки на экране
                      final RenderBox? renderBox = iconKey.currentContext?.findRenderObject() as RenderBox?;
                      if (renderBox != null) {
                        final position = renderBox.localToGlobal(Offset.zero);
                        final size = renderBox.size;
                        final iconCenter = Offset(
                          position.dx + size.width / 2,
                          position.dy + size.height / 2,
                        );

                        Navigator.of(context).push(
                          IconScaleRoute(
                            startPosition: iconCenter,
                            startSize: sizes['iconSize']!,
                            iconAsset: imagePaths[index][0],
                            child: NotesScreen(myList: listOfLists),
                          ),
                        );
                      } else {
                        // Fallback на обычный переход, если не удалось получить позицию
                        Navigator.of(context).push(
                          CupertinoPageRoute(
                            builder: (context) => NotesScreen(myList: listOfLists),
                          ),
                        );
                      }
                    }
                  },
                  child: ClipRRect(
                    key: iconKey,
                    borderRadius: BorderRadius.circular(14.0),
                    child: Image.asset(
                      imagePaths[index][0],
                      width: sizes['iconSize']!,
                      height: sizes['iconSize']!,
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: EdgeInsets.only(left: sizes['spacing']!, right: sizes['spacing']!),
              child: FittedBox(
                fit: BoxFit.none,
                child: Text(
                  imagePaths[index][1],
                  style: TextStyle(fontSize: 7, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
