import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_settings.dart';
import 'fake_notes_defaults.dart';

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
    case 1: return 'Январь';
    case 2: return 'Февраль';
    case 3: return 'Март';
    case 4: return 'Апрель';
    case 5: return 'Май';
    case 6: return 'Июнь';
    case 7: return 'Июль';
    case 8: return 'Август';
    case 9: return 'Сентябрь';
    case 10: return 'Октябрь';
    case 11: return 'Ноябрь';
    case 12: return 'Декабрь';
    default: return 'Месяц';
  }
}

String _yy2(int year) => (year % 100).toString().padLeft(2, '0');

class _NoteItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NoteItem({required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return CupertinoListTile.notched(
      title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel), maxLines: 1, overflow: TextOverflow.ellipsis),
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
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: CupertinoColors.tertiaryLabel),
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

class NotesScreen extends StatefulWidget {
  final List<List<String>> myList;
  NotesScreen({required this.myList});

  @override
  _NotesScreenState createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final AppSettings appSettings = AppSettings();
  bool _pinnedExpanded = true;

  @override
  void initState() {
    super.initState();
    _reloadAll();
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

  FakeNoteSettings? _fakeById(String id) {
    try {
      return appSettings.fakeNotes.firstWhere((n) => n.id == id);
    } catch (_) {
      return null;
    }
  }

  FakeNoteSettings _fallbackBaseById(String id) {
    return kBaseFakeNotes.firstWhere((e) => e.id == id);
  }

  _NoteItem _fakeItem(FakeNoteSettings n) {
    return _NoteItem(
      title: n.displayTitle,
      subtitle: n.displaySubtitle,
      onTap: () => openNoteDetailScreen(
        context,
        n.title.trim(),          // <-- ВАЖНО: реальный title (может быть пустым)
        n.list,
        numbered: false,
      ),
    );
  }

  _NoteItem _fakeItemById(String id) {
    final n = _fakeById(id);
    final base = _fallbackBaseById(id);
    final note = n ?? base;

    return _NoteItem(
      title: note.displayTitle,
      subtitle: note.displaySubtitle,
      onTap: () => openNoteDetailScreen(
        context,
        note.title.trim(),       // <-- ВАЖНО: реальный title (может быть пустым)
        note.list,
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

      items.add(_NoteItem(
        title: template.title,
        subtitle: '$dateToken ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
        onTap: () => openNoteDetailScreen(context, template.title, zametkiList, numbered: true),
      ));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = appSettings.currentFakeYear;

    // ───── PINNED ─────
    final List<Widget> pinned = [_fakeItemById('buy_water')];

    // 2 выбранных шаблона в pinned (как раньше) — ЭТО ШАБЛОНЫ, значит numbered:true
    for (int index = 0; index < appSettings.selectedTemplates.length && index < 2; index++) {
      final template = appSettings.selectedTemplates[index];
      final List<String> zametkiList = (index < widget.myList.length) ? widget.myList[index] : <String>[];

      pinned.add(_NoteItem(
        title: template.title,
        subtitle: '10.06.24 ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
        onTap: () => openNoteDetailScreen(context, template.title, zametkiList, numbered: true),
      ));
    }

    // ───── Fake notes (кроме buy_water), фильтр будущих ─────
    List<FakeNoteSettings> fakeAll = appSettings.fakeNotes.where((n) => n.id != 'buy_water').toList();
    if (fakeAll.isEmpty && appSettings.fakeNotes.isEmpty) {
      fakeAll = kBaseFakeNotes.where((n) => n.id != 'buy_water').toList();
    }

    fakeAll = fakeAll.where((n) => n.year <= currentYear).toList();

    final Map<int, List<FakeNoteSettings>> currentYearByMonth = {};
    final Map<int, List<FakeNoteSettings>> otherYears = {};

    int? maxYearWithNotes;

    for (final n in fakeAll) {
      maxYearWithNotes = (maxYearWithNotes == null) ? n.year : (n.year > maxYearWithNotes! ? n.year : maxYearWithNotes);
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

    // ───── templates >2 ─────
    List<_NoteItem> templatesAfter2Items = [];

    if (appSettings.selectedTemplates.length > 2) {
      if (hasCurrentYearMonths) {
        final newest = currentYearByMonth[newestMonthInCurrentYear]!.first;
        templatesAfter2Items = _buildTemplatesAfter2(newest.displayDateToken);
      } else {
        if (maxYearWithNotes == null) {
          templatesAfter2Items = _buildTemplatesAfter2('10.01.${_yy2(currentYear)}');
        } else {
          final targetYear = maxYearWithNotes!;
          final yearNotes = otherYears[targetYear] ?? <FakeNoteSettings>[];
          if (yearNotes.isNotEmpty) {
            templatesAfter2Items = _buildTemplatesAfter2(yearNotes.first.displayDateToken);
          } else {
            templatesAfter2Items = _buildTemplatesAfter2('10.01.${_yy2(targetYear)}');
          }
        }
      }
    }

    final yearsSortedDesc = otherYears.keys.toList()..sort((a, b) => b.compareTo(a));

    // ───── Sections ─────
    final List<Widget> sections = [];

    sections.add(
      CupertinoListSection.insetGrouped(
        hasLeading: false,
        header: GestureDetector(
          onTap: () => setState(() => _pinnedExpanded = !_pinnedExpanded),
          child: Padding(
            padding: const EdgeInsets.only(left: 0, right: 16, top: 10, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Закреплено', style: TextStyle(fontSize: 24)),
                Icon(
                  _pinnedExpanded ? CupertinoIcons.chevron_down : CupertinoIcons.chevron_right,
                  size: 24,
                  color: _notesAccent,
                ),
              ],
            ),
          ),
        ),
        children: _pinnedExpanded ? pinned : <Widget>[],
      ),
    );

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

    for (final year in yearsSortedDesc) {
      final list = otherYears[year] ?? <FakeNoteSettings>[];

      final bool injectHere =
      (!hasCurrentYearMonths && maxYearWithNotes != null && year == maxYearWithNotes && templatesAfter2Items.isNotEmpty);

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

    int totalCount = pinned.length;
    for (final m in currentYearByMonth.keys) totalCount += currentYearByMonth[m]!.length;
    for (final y in otherYears.keys) totalCount += otherYears[y]!.length;
    totalCount += (appSettings.selectedTemplates.length > 2) ? (appSettings.selectedTemplates.length - 2) : 0;

    return CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: _notesAccent,
        scaffoldBackgroundColor: _notesScaffoldGray,
        barBackgroundColor: _notesScaffoldGray,
        textTheme: const CupertinoTextThemeData(
          navTitleTextStyle: TextStyle(inherit: false, fontSize: 22, fontWeight: FontWeight.w600, color: Color(0xff000000)),
          navLargeTitleTextStyle: TextStyle(inherit: false, fontSize: 40, fontWeight: FontWeight.bold, letterSpacing: 0.37, color: Color(0xff000000)),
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
                      suffixIcon: const Icon(CupertinoIcons.mic_fill, color: CupertinoColors.tertiaryLabel, size: 24),
                      suffixMode: OverlayVisibilityMode.always,
                    ),
                  ),
                ),
                SliverList(delegate: SliverChildListDelegate(sections)),
                SliverToBoxAdapter(child: SizedBox(height: _kBottomBarHeight + MediaQuery.of(context).padding.bottom)),
              ],
            ),
            Align(alignment: Alignment.bottomCenter, child: _NotesBottomBar(count: totalCount)),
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
                Text(noteTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(body, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w400, height: 1.35)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
