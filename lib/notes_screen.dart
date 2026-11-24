import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'fake_notes_defaults.dart';

// ─────────────────────────────────────────────
// Внешний вид «Заметок». Размеры (pt) сняты со скриншота iPhone
// шириной 390 pt с увеличенным размером текста — он примерно на 18%
// крупнее стандартного iOS. Подгонять под эталон нужно здесь.
// ─────────────────────────────────────────────
const Color _notesAccent = Color(0xFFE5BE20);
const Color _notesScaffoldGray = Color(0xFFF2F2F7); // systemGroupedBackground
const double _kBottomBarHeight = 49; // высота тулбара iOS

const double _kLargeTitleSize = 38;
const double _kNavTitleSize = 20;
const double _kNavActionSize = 20; // «‹ Папки»
const double _kSectionHeaderSize = 24;
const double _kRowTitleSize = 20;
const double _kRowSubtitleSize = 17;
const double _kSearchTextSize = 20;
const double _kNavIconSize = 30;
const double _kToolbarIconSize = 28;
const double _kNoteDateSize = 15;
const double _kNoteTitleSize = 32;
const double _kNoteBodySize = 20;

/// Между датой и текстом в подзаголовке iOS оставляет увеличенный промежуток.
const String _kDateGap = '  ';

/// Пункт нумерованного списка, как в эталоне: «1.Пиво».
String _numbered(int index, String item) => '${index + 1}.$item';

const TextStyle _sectionHeaderStyle = TextStyle(
  fontSize: _kSectionHeaderSize,
  fontWeight: FontWeight.w700,
  color: CupertinoColors.black,
);

/// Тёмные значки строки состояния (время, сеть, заряд) на светлом фоне.
const SystemUiOverlayStyle _darkStatusBar = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark, // Android
  statusBarBrightness: Brightness.light, // iOS
);

const List<String> _monthsGenitiveRu = [
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];

/// Дата над текстом заметки, как в iOS: «15 января 2026 г. в 12:30».
/// Время у фейковых данных не хранится, поэтому оно берётся стабильное
/// «случайное» из [seed] — при каждом открытии одно и то же.
String _noteDateLabel(DateTime date, String seed) {
  final hash = seed.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
  final hour = 9 + hash % 13; // 9..21
  final minute = (hash ~/ 13) % 60;
  final mm = minute.toString().padLeft(2, '0');
  return '${date.day} ${_monthsGenitiveRu[date.month - 1]} ${date.year} г. в $hour:$mm';
}

/// «dd.mm.yyyy» (или «dd.mm.yy») → дата.
DateTime? _parseDateToken(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  final d = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final y = int.tryParse(parts[2]);
  if (d == null || m == null || y == null) return null;
  return DateTime(y < 100 ? 2000 + y : y, m, d);
}

String _notesCount(int n) {
  if (n % 10 == 1 && n % 100 != 11) return '$n заметка';
  if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)) return '$n заметки';
  return '$n заметок';
}


String _yyyy(int year) => year.toString().padLeft(4, '0');

/// Дата на 1 день меньше, чем у заметки n (dd.mm.yyyy).
String _dateTokenMinusOneDay(FakeNoteSettings n) {
  final dt = DateTime(n.year, n.month, n.day).subtract(const Duration(days: 1));
  final dd = dt.day.toString().padLeft(2, '0');
  final mm = dt.month.toString().padLeft(2, '0');
  return '$dd.$mm.${_yyyy(dt.year)}';
}

class _NoteItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NoteItem({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoListTile.notched(
      title: Text(
        title,
        style: const TextStyle(fontSize: _kRowTitleSize, fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: _kRowSubtitleSize, color: CupertinoColors.secondaryLabel),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: onTap,
    );
  }
}

class _NotesBottomBar extends StatelessWidget {
  final int count;
  const _NotesBottomBar({required this.count});

  @override
  Widget build(BuildContext context) {
    return _BlurredToolbar(
      child: Row(
        children: [
          const SizedBox(width: 44),
          Expanded(
            child: Center(
              child: Text(
                _notesCount(count),
                style: const TextStyle(fontSize: 12, color: CupertinoColors.label),
              ),
            ),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              onPressed: () {},
              child: const Icon(CupertinoIcons.square_pencil, color: _notesAccent, size: _kToolbarIconSize),
            ),
          ),
        ],
      ),
    );
  }
}

/// Нижний тулбар iOS: полупрозрачный, с размытием того, что под ним,
/// и тонкой линией сверху.
class _BlurredToolbar extends StatelessWidget {
  const _BlurredToolbar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _notesScaffoldGray.withValues(alpha: 0.8),
            border: const Border(top: BorderSide(color: CupertinoColors.separator, width: 0.33)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: _kBottomBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Делает iOS-похожее "уезжает вверх / выезжает вниз" для тела pinned-секции
/// (разделители сохраняем вручную внутри _PinnedAnimatedBody)
class _PinnedAnimatedBody extends StatelessWidget {
  final Animation<double> animation;
  final List<Widget> children;

  const _PinnedAnimatedBody({
    required this.animation,
    required this.children,
  });

  List<Widget> _withDividers(List<Widget> items) {
    final out = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      out.add(items[i]);
      if (i != items.length - 1) {
        out.add(
          Padding(
            padding: const EdgeInsets.only(left: 28, right: 0),
            child: Container(
              height: 0.35,
              color: CupertinoColors.separator,
            ),
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        if (t == 0) return const SizedBox.shrink();

        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t,
            child: Transform.translate(
              offset: Offset(0, (-1 + t) * 24),
              child: Opacity(
                opacity: t,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _withDividers(children),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class NotesScreen extends StatefulWidget {
  final List<List<String>> myList;
  NotesScreen({required this.myList});

  @override
  _NotesScreenState createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with SingleTickerProviderStateMixin {
  final AppSettings appSettings = AppSettings();
  bool _pinnedExpanded = true;

  static const String _kPinnedExpandedKey = 'notes_pinned_expanded';

  late final AnimationController _pinnedCtrl;
  late final Animation<double> _pinnedAnim;

  @override
  void initState() {
    super.initState();

    _pinnedCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _pinnedAnim = CurvedAnimation(parent: _pinnedCtrl, curve: Curves.easeInOutCubic);
    _pinnedCtrl.value = _pinnedExpanded ? 1.0 : 0.0;

    _loadPinnedExpanded().then((_) {
      if (!mounted) return;
      setState(() {});
    });

    _reloadAll();
  }

  @override
  void dispose() {
    _pinnedCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPinnedExpanded() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_kPinnedExpandedKey);
    if (saved == null) return;

    _pinnedExpanded = saved;
    _pinnedCtrl.value = _pinnedExpanded ? 1.0 : 0.0;
  }

  Future<void> _savePinnedExpanded() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinnedExpandedKey, _pinnedExpanded);
  }

  Future<void> _reloadAll() async {
    await appSettings.loadSettings();
    if (!mounted) return;
    setState(() {});
  }

  void openNoteDetailScreen(
      BuildContext context,
      String noteTitle,
      List<String> list, {
        required bool numbered,
        DateTime? date,
      }) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => NoteDetailScreen(
          noteTitle: noteTitle,
          myList: list,
          numbered: numbered,
          date: date,
        ),
      ),
    );
  }

  _NoteItem _fakeItem(FakeNoteSettings n) {
    return _NoteItem(
      title: n.displayTitle,
      subtitle: n.displaySubtitle,
      onTap: () => openNoteDetailScreen(
        context,
        n.title.trim(),
        n.list,
        numbered: false,
        date: DateTime(n.year, n.month, n.day),
      ),
    );
  }


  List<_NoteItem> _buildTemplatesAfter2(String dateToken) {
    final items = <_NoteItem>[];
    if (appSettings.selectedTemplates.length <= 2) return items;

    for (int index = 2; index < appSettings.selectedTemplates.length; index++) {
      final template = appSettings.selectedTemplates[index];
      final List<String> zametkiList = (index < widget.myList.length) ? widget.myList[index] : <String>[];

      items.add(
        _NoteItem(
          title: template.title,
          subtitle: '$dateToken$_kDateGap${zametkiList.isNotEmpty ? _numbered(0, zametkiList[0]) : ''}',
          onTap: () => openNoteDetailScreen(context, template.title, zametkiList,
              numbered: true, date: _parseDateToken(dateToken)),
        ),
      );
    }
    return items;
  }

  /// ─────────────────────────────────────────
  /// PINNED items builder
  ///
  /// Порядок:
  /// 1) самая свежая pinned fake note
  /// 2) 2 выбранных шаблона (дата = pinnedFirst - 1 день)
  /// 3) остальные pinned fake notes
  /// ─────────────────────────────────────────
  List<Widget> _buildPinnedItems({
    required int currentYear,
    required String fallbackTemplateDateToken,
  }) {
    // pinned fake notes (не показываем будущие года)
    final pinnedFakes = appSettings.fakeNotes
        .where((n) => n.pinned && n.year <= currentYear)
        .toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey)); // новые выше

    // ✅ дата для 2 шаблонов в pinned:
    // если есть pinned — берём pinned[0] - 1 день, иначе fallback
    final String tokenForPinnedTemplates =
    pinnedFakes.isNotEmpty ? _dateTokenMinusOneDay(pinnedFakes.first) : fallbackTemplateDateToken;

    final pinnedWidgets = <Widget>[];

    if (pinnedFakes.isNotEmpty) {
      pinnedWidgets.add(_fakeItem(pinnedFakes.first));
    }

    // 2 выбранных шаблона (после первой pinned)
    for (int index = 0; index < appSettings.selectedTemplates.length && index < 2; index++) {
      final template = appSettings.selectedTemplates[index];
      final List<String> zametkiList = (index < widget.myList.length) ? widget.myList[index] : <String>[];

      pinnedWidgets.add(
        _NoteItem(
          title: template.title,
          subtitle: '$tokenForPinnedTemplates$_kDateGap${zametkiList.isNotEmpty ? _numbered(0, zametkiList[0]) : ''}',
          onTap: () => openNoteDetailScreen(context, template.title, zametkiList,
              numbered: true, date: _parseDateToken(tokenForPinnedTemplates)),
        ),
      );
    }

    // остальные pinned fake notes (после шаблонов)
    if (pinnedFakes.length >= 2) {
      for (int i = 1; i < pinnedFakes.length; i++) {
        pinnedWidgets.add(_fakeItem(pinnedFakes[i]));
      }
    }

    return pinnedWidgets;
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = appSettings.currentFakeYear;

    // ─────────────────────────────────────────
    // Fake notes (НЕ pinned), фильтр будущих
    // ─────────────────────────────────────────
    List<FakeNoteSettings> fakeAll = appSettings.fakeNotes.where((n) => !n.pinned).toList();

    // fallback если вдруг пусто (и/или первый запуск) — берём базу
    if (fakeAll.isEmpty && appSettings.fakeNotes.isEmpty) {
      fakeAll = kBaseFakeNotes.where((n) => !n.pinned).toList();
    }

    // будущие года не показываем
    fakeAll = fakeAll.where((n) => n.year <= currentYear).toList();

    final Map<int, List<FakeNoteSettings>> currentYearByMonth = {};
    final Map<int, List<FakeNoteSettings>> otherYears = {};

    int? maxYearWithNotes;

    for (final n in fakeAll) {
      maxYearWithNotes = (maxYearWithNotes == null)
          ? n.year
          : (n.year > maxYearWithNotes! ? n.year : maxYearWithNotes);

      if (n.year == currentYear) {
        currentYearByMonth.putIfAbsent(n.month, () => []).add(n);
      } else {
        otherYears.putIfAbsent(n.year, () => []).add(n);
      }
    }

    for (final m in currentYearByMonth.keys) {
      currentYearByMonth[m]!.sort((a, b) => b.sortKey.compareTo(a.sortKey));
    }
    for (final y in otherYears.keys) {
      otherYears[y]!.sort((a, b) => b.sortKey.compareTo(a.sortKey));
    }

    final monthsSortedDesc = currentYearByMonth.keys.toList()..sort((a, b) => b.compareTo(a));
    final bool hasCurrentYearMonths = monthsSortedDesc.isNotEmpty;
    final int newestMonthInCurrentYear = hasCurrentYearMonths ? monthsSortedDesc.first : 0;

    // ─────────────────────────────────────────
    // dateToken для шаблонов (fallback) и TemplatesAfter2
    // ─────────────────────────────────────────
    String templateDateToken;

    if (hasCurrentYearMonths) {
      templateDateToken = currentYearByMonth[newestMonthInCurrentYear]!.first.displayDateToken;
    } else {
      if (maxYearWithNotes == null) {
        templateDateToken = '10.01.${_yyyy(currentYear)}';
      } else {
        final targetYear = maxYearWithNotes!;
        final yearNotes = otherYears[targetYear] ?? <FakeNoteSettings>[];
        templateDateToken =
        yearNotes.isNotEmpty ? yearNotes.first.displayDateToken : '10.01.${_yyyy(targetYear)}';
      }
    }

    // ─────────────────────────────────────────
    // Templates > 2 (встраиваем в самый свежий месяц)
    // ─────────────────────────────────────────
    List<_NoteItem> templatesAfter2Items = [];
    if (appSettings.selectedTemplates.length > 2) {
      templatesAfter2Items = _buildTemplatesAfter2(templateDateToken);
    }

    final yearsSortedDesc = otherYears.keys.toList()..sort((a, b) => b.compareTo(a));

    // ─────────────────────────────────────────
    // PINNED section items
    // ─────────────────────────────────────────
    final pinnedItems = _buildPinnedItems(
      currentYear: currentYear,
      fallbackTemplateDateToken: templateDateToken,
    );

    // ─────────────────────────────────────────
    // Sections
    // ─────────────────────────────────────────
    final List<Widget> sections = [];

    if (pinnedItems.isNotEmpty) {
      sections.add(
        CupertinoListSection.insetGrouped(
          hasLeading: false,
          header: GestureDetector(
            onTap: () {
              setState(() {
                _pinnedExpanded = !_pinnedExpanded;
              });

              if (_pinnedExpanded) {
                _pinnedCtrl.forward();
              } else {
                _pinnedCtrl.reverse();
              }

              _savePinnedExpanded();
            },
            child: Padding(
              padding: const EdgeInsets.only(left: 0, right: 16, top: 0, bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Закреплено', style: _sectionHeaderStyle),
                  AnimatedBuilder(
                    animation: _pinnedAnim,
                    builder: (context, _) {
                      final angle = (-1.57079632679) * (1.0 - _pinnedAnim.value);
                      return Transform.rotate(
                        angle: angle,
                        child: const Icon(CupertinoIcons.chevron_down, size: 20, color: _notesAccent),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          children: <Widget>[
            _PinnedAnimatedBody(
              animation: _pinnedAnim,
              children: pinnedItems,
            ),
          ],
        ),
      );
    }

    // Current year months
    if (hasCurrentYearMonths) {
      for (final month in monthsSortedDesc) {
        final monthNotes = currentYearByMonth[month]!;
        final children = <Widget>[];

        children.add(_fakeItem(monthNotes.first));

        if (month == newestMonthInCurrentYear && templatesAfter2Items.isNotEmpty) {
          children.addAll(templatesAfter2Items);
        }

        for (int i = 1; i < monthNotes.length; i++) {
          children.add(_fakeItem(monthNotes[i]));
        }

        sections.add(
          CupertinoListSection.insetGrouped(
            hasLeading: false,
            header: Padding(
              padding: const EdgeInsets.only(left: 0, top: 0, bottom: 6),
              child: Text(monthNameRu(month), style: _sectionHeaderStyle),
            ),
            children: children,
          ),
        );
      }
    } else {
      if (maxYearWithNotes == null && templatesAfter2Items.isNotEmpty) {
        sections.add(
          CupertinoListSection.insetGrouped(
            hasLeading: false,
            header: const Padding(
              padding: EdgeInsets.only(left: 0, top: 0, bottom: 6),
              child: Text('Январь', style: _sectionHeaderStyle),
            ),
            children: templatesAfter2Items,
          ),
        );
      }
    }

    // Other years
    for (final year in yearsSortedDesc) {
      final list = otherYears[year] ?? <FakeNoteSettings>[];

      final bool injectHere = (!hasCurrentYearMonths &&
          maxYearWithNotes != null &&
          year == maxYearWithNotes &&
          templatesAfter2Items.isNotEmpty);

      final children = <Widget>[];
      if (list.isNotEmpty) {
        children.add(_fakeItem(list.first));
        if (injectHere) children.addAll(templatesAfter2Items);
        for (int i = 1; i < list.length; i++) children.add(_fakeItem(list[i]));
      }

      if (children.isNotEmpty) {
        sections.add(
          CupertinoListSection.insetGrouped(
            hasLeading: false,
            header: Padding(
              padding: const EdgeInsets.only(left: 0, top: 0, bottom: 6),
              child: Text('$year', style: _sectionHeaderStyle),
            ),
            children: children,
          ),
        );
      }
    }

    // ─────────────────────────────────────────
    // Total count (для нижней полосы)
    // ─────────────────────────────────────────
    int totalCount = pinnedItems.length;

    for (final m in currentYearByMonth.keys) totalCount += currentYearByMonth[m]!.length;
    for (final y in otherYears.keys) totalCount += otherYears[y]!.length;

    totalCount += templatesAfter2Items.length;

    return CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: _notesAccent,
        scaffoldBackgroundColor: _notesScaffoldGray,
        barBackgroundColor: _notesScaffoldGray,
        textTheme: const CupertinoTextThemeData(
          navTitleTextStyle: TextStyle(
              inherit: false, fontSize: _kNavTitleSize, fontWeight: FontWeight.w600, color: Color(0xff000000)),
          navLargeTitleTextStyle: TextStyle(
              inherit: false,
              fontSize: _kLargeTitleSize,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.37,
              color: Color(0xff000000)),
          navActionTextStyle: TextStyle(inherit: false, fontSize: _kNavActionSize, color: _notesAccent),
        ),
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _darkStatusBar,
        child: CupertinoPageScaffold(
        backgroundColor: _notesScaffoldGray,
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                CupertinoSliverNavigationBar(
                  backgroundColor: _notesScaffoldGray,
                  border: null,
                  stretch: true,
                  previousPageTitle: 'Папки',
                  largeTitle: const Text('Заметки'),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    onPressed: () {},
                    child: const Icon(CupertinoIcons.ellipsis_circle, size: _kNavIconSize, color: _notesAccent),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: CupertinoSearchTextField(
                      placeholder: 'Поиск',
                      style: const TextStyle(fontSize: _kSearchTextSize),
                      onSubmitted: (query) {},
                      suffixIcon:
                      const Icon(CupertinoIcons.mic_fill, color: CupertinoColors.secondaryLabel, size: 20),
                      suffixMode: OverlayVisibilityMode.always,
                    ),
                  ),
                ),
                SliverList(delegate: SliverChildListDelegate(sections)),
                SliverToBoxAdapter(
                  child: SizedBox(height: _kBottomBarHeight + MediaQuery.of(context).padding.bottom),
                ),
              ],
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: _NotesBottomBar(count: totalCount),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class NoteDetailScreen extends StatelessWidget {
  final String noteTitle;
  final List<String> myList;
  final bool numbered;

  /// Дата над текстом; без неё строка с датой не показывается.
  final DateTime? date;

  const NoteDetailScreen({
    super.key,
    required this.noteTitle,
    required this.myList,
    required this.numbered,
    this.date,
  });

  @override
  Widget build(BuildContext context) {
    final body = numbered
        ? myList.asMap().entries.map((e) => _numbered(e.key, e.value)).join('\n')
        : myList.join('\n');
    final bottomInset = _kBottomBarHeight + MediaQuery.of(context).padding.bottom;

    return CupertinoTheme(
      data: const CupertinoThemeData(primaryColor: _notesAccent),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _darkStatusBar,
        child: CupertinoPageScaffold(
          backgroundColor: CupertinoColors.white,
          navigationBar: CupertinoNavigationBar(
            backgroundColor: CupertinoColors.white,
            previousPageTitle: 'Заметки',
            border: null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  onPressed: () {},
                  child: const Icon(CupertinoIcons.share, size: _kNavIconSize - 2, color: _notesAccent),
                ),
                const SizedBox(width: 16),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  onPressed: () {},
                  child: const Icon(CupertinoIcons.ellipsis_circle, size: _kNavIconSize, color: _notesAccent),
                ),
              ],
            ),
          ),
          child: Stack(
            children: [
              SafeArea(
                top: false,
                bottom: false,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (date != null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _noteDateLabel(date!, noteTitle + body),
                              style: const TextStyle(fontSize: _kNoteDateSize, color: CupertinoColors.secondaryLabel),
                            ),
                          ),
                        ),
                      if (noteTitle.trim().isNotEmpty) ...[
                        Text(
                          noteTitle,
                          style: const TextStyle(fontSize: _kNoteTitleSize, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(body, style: const TextStyle(fontSize: _kNoteBodySize, height: 1.3)),
                    ],
                  ),
                ),
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: _NoteDetailToolbar(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Нижняя панель открытой заметки: чек-лист, камера, рисование, новая заметка.
class _NoteDetailToolbar extends StatelessWidget {
  const _NoteDetailToolbar();

  @override
  Widget build(BuildContext context) {
    const icons = [
      CupertinoIcons.checkmark_circle,
      CupertinoIcons.camera,
      CupertinoIcons.pencil_circle,
      CupertinoIcons.square_pencil,
    ];
    return _BlurredToolbar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final icon in icons)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              onPressed: () {},
              child: Icon(icon, color: _notesAccent, size: _kToolbarIconSize),
            ),
        ],
      ),
    );
  }
}
