import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_settings.dart';
import 'fake_notes_defaults.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color _notesAccent = Color(0xFFE5BE20);
const Color _notesScaffoldGray = Color(0xFFF5F5F7);
const double _kBottomBarHeight = 56;

String _notesCount(int n) {
  if (n % 10 == 1 && n % 100 != 11) return '$n заметка';
  if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)) return '$n заметки';
  return '$n заметок';
}

String _monthNameRu(int month) {
  switch (month) {
    case 1:
      return 'Январь';
    case 2:
      return 'Февраль';
    case 3:
      return 'Март';
    case 4:
      return 'Апрель';
    case 5:
      return 'Май';
    case 6:
      return 'Июнь';
    case 7:
      return 'Июль';
    case 8:
      return 'Август';
    case 9:
      return 'Сентябрь';
    case 10:
      return 'Октябрь';
    case 11:
      return 'Ноябрь';
    case 12:
      return 'Декабрь';
    default:
      return 'Месяц';
  }
}

String _yy2(int year) => (year % 100).toString().padLeft(2, '0');

/// ✅ дата на 1 день меньше, чем у заметки n (dd.mm.yy)
String _dateTokenMinusOneDay(FakeNoteSettings n) {
  final dt = DateTime(n.year, n.month, n.day).subtract(const Duration(days: 1));
  final dd = dt.day.toString().padLeft(2, '0');
  final mm = dt.month.toString().padLeft(2, '0');
  final yy = (dt.year % 100).toString().padLeft(2, '0');
  return '$dd.$mm.$yy';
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
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel),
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
    return Container(
      decoration: BoxDecoration(
        color: _notesScaffoldGray.withOpacity(0.92),
        border: const Border(top: BorderSide(color: CupertinoColors.separator, width: 0.3)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _kBottomBarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const SizedBox(width: 44),
                Expanded(
                  child: Center(
                    child: Text(
                      _notesCount(count),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: CupertinoColors.tertiaryLabel,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: () {},
                    child: const Icon(CupertinoIcons.create, color: _notesAccent, size: 28),
                  ),
                ),
              ],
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
      }) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => NoteDetailScreen(
          noteTitle: noteTitle,
          myList: list,
          numbered: numbered,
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
      ),
    );
  }

  int _sortKey(FakeNoteSettings n) => DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;

  List<_NoteItem> _buildTemplatesAfter2(String dateToken) {
    final items = <_NoteItem>[];
    if (appSettings.selectedTemplates.length <= 2) return items;

    for (int index = 2; index < appSettings.selectedTemplates.length; index++) {
      final template = appSettings.selectedTemplates[index];
      final List<String> zametkiList = (index < widget.myList.length) ? widget.myList[index] : <String>[];

      items.add(
        _NoteItem(
          title: template.title,
          subtitle: '$dateToken ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
          onTap: () => openNoteDetailScreen(context, template.title, zametkiList, numbered: true),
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
      ..sort((a, b) => _sortKey(b).compareTo(_sortKey(a))); // новые выше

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
          subtitle: '$tokenForPinnedTemplates ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
          onTap: () => openNoteDetailScreen(context, template.title, zametkiList, numbered: true),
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
      currentYearByMonth[m]!.sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));
    }
    for (final y in otherYears.keys) {
      otherYears[y]!.sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));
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
        templateDateToken = '10.01.${_yy2(currentYear)}';
      } else {
        final targetYear = maxYearWithNotes!;
        final yearNotes = otherYears[targetYear] ?? <FakeNoteSettings>[];
        templateDateToken =
        yearNotes.isNotEmpty ? yearNotes.first.displayDateToken : '10.01.${_yy2(targetYear)}';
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
              padding: const EdgeInsets.only(left: 0, right: 16, top: 10, bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Закреплено', style: TextStyle(fontSize: 24)),
                  AnimatedBuilder(
                    animation: _pinnedAnim,
                    builder: (context, _) {
                      final angle = (-1.57079632679) * (1.0 - _pinnedAnim.value);
                      return Transform.rotate(
                        angle: angle,
                        child: const Icon(CupertinoIcons.chevron_down, size: 24, color: _notesAccent),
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
              padding: const EdgeInsets.only(left: 0, top: 10, bottom: 6),
              child: Text(_monthNameRu(month), style: const TextStyle(fontSize: 24)),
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
              padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
              child: Text('Январь', style: TextStyle(fontSize: 24)),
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
              padding: const EdgeInsets.only(left: 0, top: 10, bottom: 6),
              child: Text('$year', style: const TextStyle(fontSize: 24)),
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
          navTitleTextStyle: TextStyle(inherit: false, fontSize: 22, fontWeight: FontWeight.w600, color: Color(0xff000000)),
          navLargeTitleTextStyle: TextStyle(
              inherit: false,
              fontSize: 40,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.37,
              color: Color(0xff000000)),
          navActionTextStyle: TextStyle(inherit: false, fontSize: 17, color: _notesAccent),
        ),
      ),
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
                  largeTitle: const Text('Заметки'),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: () {},
                    child: const Icon(CupertinoIcons.ellipsis_circle, size: 30, color: _notesAccent),
                  ),
                ),
                CupertinoSliverRefreshControl(onRefresh: _reloadAll),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: CupertinoSearchTextField(
                      placeholder: 'Поиск',
                      style: const TextStyle(fontSize: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      onSubmitted: (query) {},
                      suffixIcon:
                      const Icon(CupertinoIcons.mic_fill, color: CupertinoColors.tertiaryLabel, size: 24),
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
    );
  }
}

class NoteDetailScreen extends StatelessWidget {
  final String noteTitle;
  final List<String> myList;
  final bool numbered;

  const NoteDetailScreen({
    required this.noteTitle,
    required this.myList,
    required this.numbered,
  });

  @override
  Widget build(BuildContext context) {
    final body = numbered
        ? myList.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')
        : myList.join('\n');

    return CupertinoTheme(
      data: CupertinoThemeData(primaryColor: _notesAccent),
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemBackground,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: CupertinoColors.systemBackground,
          previousPageTitle: "Заметки",
          border: null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {},
                child: const Icon(CupertinoIcons.share, size: 26, color: _notesAccent),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {},
                child: const Icon(CupertinoIcons.ellipsis_circle, size: 26, color: _notesAccent),
              ),
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (noteTitle.trim().isNotEmpty) ...[
                  Text(noteTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                Text(body, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w400, height: 1.35)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
