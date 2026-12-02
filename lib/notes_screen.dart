import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'fake_notes_defaults.dart';
import 'icon_scale_route.dart' show CriticallyDampedSpringCurve;
import 'notes_glass.dart';

// ─────────────────────────────────────────────
// «Заметки» как в iOS 27 (iPhone 14, крупный текст). Все размеры в pt
// сняты с видео; откуда какое число — docs/NOTES_REDESIGN_PLAN.md.
// Вертикальные координаты в комментариях — от верха экрана iPhone 14
// (строка состояния 47 pt); в коде они отсчитываются от safe area.
// ─────────────────────────────────────────────
const Color _bg = Color(0xFFF0EFF5); // замер по кадрам 1170×2532
const Color _secondary = Color(0xFF7F7E82); // замер: серый текст на видео темнее системного
const Color _label = Color(0xFF000000);
/// Текст открытой заметки мягче чёрного (≈ #323232 в кадре).
const Color _noteText = Color(0xFF393939); // замер: текст заметки (заголовок #343434)
const Color _divider = Color(0xFFE5E5EA);
const Color _rowHighlight = Color(0xFFCBCAD0); // замер подсветки строки при нажатии
const Color _chevronGrey = Color(0xFF7F7E82);

const double _cardMargin = 16; // замер: карточка x16…374 (ширина 358)
const double _cardRadius = 26;
const double _rowHeight = 70.33;
const double _textInset = 28; // от края карточки до текста
const double _dividerRightInset = 20; // разделитель x44…354, 1 pt

const double _largeTitleSize = 38.5; // подгонка Roboto под высоту SF-заглавной на кадрах
const double _countSize = 19;
const double _sectionSize = 24.5;
const double _rowTitleSize = 21;
const double _rowSubtitleSize = 17;

const double _noteDateSize = 17.5;
const double _noteTitleSize = 33;
const double _noteBodySize = 21;
const double _noteBodyHeight = 1.43; // строка ≈ 30 pt
const double _noteSideInset = 25;

/// Высота строки с датой над заметкой: при открытии она спрятана под
/// шапкой и появляется, если потянуть текст вниз.
const double _noteDateBlock = 23;

// Стеклянные кнопки.
const double _topCircle = 44; // «назад», «…»
const double _topSideInset = 16;
const double _bottomHeight = 48; // поиск, тулбар, «новая заметка»
const double _bottomSideInset = 28; // замер: нижние стеклянные элементы от краёв 28
const double _bottomGap = 12;
const double _detailCapsuleWidth = 112.3; // «поделиться» + «…»
const double _toolbarWidth = 186; // чек-лист, скрепка, разметка

const String _heroBack = 'notes-back';
const String _heroTopRight = 'notes-top-right';
const String _heroBottom = 'notes-bottom';
const String _heroCompose = 'notes-compose';

/// Между датой и текстом в подзаголовке iOS оставляет увеличенный промежуток.
const String _kDateGap = '  ';

/// Пункт нумерованного списка, как в эталоне: «1.Пиво».
String _numbered(int index, String item) => '${index + 1}.$item';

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

const List<String> _weekdaysRu = [
  'понедельник', 'вторник', 'среда', 'четверг', 'пятница', 'суббота', 'воскресенье',
];

/// Отступ от низа экрана до стеклянных кнопок: 28 pt на iPhone 14.
double _bottomInset(BuildContext context) => math.max(12, MediaQuery.paddingOf(context).bottom - 6);

/// Стабильное «случайное» время заметки из [seed]: у фейковых данных
/// время не хранится, а при каждом открытии оно должно быть одним и тем же.
({int hour, int minute}) _seededTime(String seed) {
  final hash = seed.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
  return (hour: 9 + hash % 13, minute: (hash ~/ 13) % 60);
}

String _hhmm(int h, int m) => '$h:${m.toString().padLeft(2, '0')}';

/// Дата над текстом заметки, как в iOS: «24 ноября 2026 г. в 16:13».
String _noteDateLabel(DateTime date, String seed) {
  final t = _seededTime(seed);
  return '${date.day} ${_monthsGenitiveRu[date.month - 1]} ${date.year} г. в ${_hhmm(t.hour, t.minute)}';
}

String _dateToken(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year.toString().padLeft(4, '0')}';

String _notesCount(int n) {
  if (n % 10 == 1 && n % 100 != 11) return '$n заметка';
  if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)) return '$n заметки';
  return '$n заметок';
}

/// Даты в списке, как в iOS. «Сегодня», «Вчера», «Предыдущие 7/30 дней»
/// работают, только если «текущий год» в настройках — настоящий;
/// иначе — месяцы текущего года и годы, как раньше.
class _Dates {
  _Dates(this.currentYear) : now = DateTime.now();

  final int currentYear;
  final DateTime now;

  bool get relative => currentYear == now.year;

  int _daysAgo(DateTime d) =>
      DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;

  String group(DateTime d) {
    if (relative) {
      final ago = _daysAgo(d);
      if (ago == 0) return 'Сегодня';
      if (ago == 1) return 'Вчера';
      if (ago >= 2 && ago <= 7) return 'Предыдущие 7 дней';
      if (ago > 7 && ago <= 30) return 'Предыдущие 30 дней';
    }
    if (d.year == currentYear) return monthNameRu(d.month);
    return '${d.year}';
  }

  /// Дата в подзаголовке: время, «Вчера», день недели или dd.mm.yyyy.
  String label(DateTime d, String seed) {
    if (relative) {
      final ago = _daysAgo(d);
      if (ago == 0) {
        final t = _seededTime(seed);
        // Сегодняшняя заметка не может быть из будущего.
        final late = t.hour > now.hour || (t.hour == now.hour && t.minute > now.minute);
        return late ? _hhmm(now.hour, now.minute) : _hhmm(t.hour, t.minute);
      }
      if (ago == 1) return 'Вчера';
      if (ago >= 2 && ago <= 6) return _weekdaysRu[d.weekday - 1];
    }
    return _dateToken(d);
  }
}

// ─────────────────────────────────────────────
// Модель строк и секций
// ─────────────────────────────────────────────

class _Row {
  _Row({required this.id, required this.title, required this.subtitle, required this.onTap});

  final String id;
  final String title;
  final String subtitle;
  final Future<void> Function() onTap;

  /// Пустая новая заметка, которая сейчас исчезнет.
  bool vanishing = false;
}

class _Section {
  _Section(this.title, this.rows, {this.pinned = false});

  final String title;
  final List<_Row> rows;
  final bool pinned;
}

/// Заметка, созданная кнопкой «новая заметка». Живёт, пока открыты «Заметки».
class _SessionNote {
  _SessionNote(this.id) : created = DateTime.now();

  final String id;
  final DateTime created;
  final TextEditingController text = TextEditingController();
  bool vanishing = false;

  List<String> get _lines => text.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

  String get title => _lines.isEmpty ? 'Новая заметка' : _lines.first;

  String get subtitle =>
      '${_hhmm(created.hour, created.minute)}$_kDateGap${_lines.length > 1 ? _lines[1] : 'Нет дополнительного текста'}';
}

// ─────────────────────────────────────────────
// Список заметок
// ─────────────────────────────────────────────

class NotesScreen extends StatefulWidget {
  final List<List<String>> myList;
  const NotesScreen({super.key, required this.myList});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with SingleTickerProviderStateMixin {
  final AppSettings appSettings = AppSettings();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _moreKey = GlobalKey();
  bool _pinnedExpanded = true;

  static const String _kPinnedExpandedKey = 'notes_pinned_expanded';

  late final AnimationController _pinnedCtrl;
  late final Animation<double> _pinnedAnim;

  final List<_SessionNote> _sessionNotes = [];
  int _sessionCounter = 0;

  @override
  void initState() {
    super.initState();
    _pinnedCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _pinnedAnim = CurvedAnimation(parent: _pinnedCtrl, curve: Curves.easeInOutCubic);
    _pinnedCtrl.value = 1;
    _loadPinnedExpanded();
    _reloadAll();
  }

  @override
  void dispose() {
    _pinnedCtrl.dispose();
    _scroll.dispose();
    for (final n in _sessionNotes) {
      n.text.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPinnedExpanded() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_kPinnedExpandedKey);
    if (saved == null || !mounted) return;
    setState(() => _pinnedExpanded = saved);
    _pinnedCtrl.value = saved ? 1 : 0;
  }

  Future<void> _togglePinned() async {
    setState(() => _pinnedExpanded = !_pinnedExpanded);
    _pinnedExpanded ? _pinnedCtrl.forward() : _pinnedCtrl.reverse();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinnedExpandedKey, _pinnedExpanded);
  }

  Future<void> _reloadAll() async {
    await appSettings.loadSettings();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openNote(String title, List<String> list,
      {required bool numbered, required bool boldTitle, DateTime? date}) {
    return Navigator.of(context).push(NotesPageRoute<void>(
      builder: (context) => NoteDetailScreen(
        noteTitle: title,
        myList: list,
        numbered: numbered,
        boldTitle: boldTitle,
        date: date,
        onCompose: _newNote,
      ),
    ));
  }

  /// «Новая заметка»: как в iOS, заметка появляется в «Сегодня» сразу,
  /// а пустая после возврата исчезает.
  Future<void> _newNote() async {
    final note = _SessionNote('new_${_sessionCounter++}');
    setState(() => _sessionNotes.insert(0, note));
    await _editSessionNote(note);
  }

  Future<void> _editSessionNote(_SessionNote note) async {
    await Navigator.of(context).push(NotesPageRoute<void>(
      builder: (context) => NoteEditorScreen(controller: note.text, onCompose: _newNote),
    ));
    if (!mounted) return;
    if (note.text.text.trim().isEmpty) {
      // Список уже на экране, пустая заметка ещё видна — затем она уходит.
      setState(() {});
      await Future<void>.delayed(const Duration(milliseconds: 380));
      if (!mounted) return;
      setState(() => note.vanishing = true);
    } else {
      setState(() {});
    }
  }

  void _removeSessionNote(String id) {
    final i = _sessionNotes.indexWhere((n) => n.id == id);
    if (i < 0) return;
    final note = _sessionNotes.removeAt(i);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => note.text.dispose());
  }

  _Row _fakeRow(FakeNoteSettings n, _Dates dates) {
    final date = DateTime(n.year, n.month, n.day);
    final seed = n.title.trim() + n.list.join('\n');
    return _Row(
      id: 'fake_${n.id}',
      title: n.displayTitle,
      subtitle: '${dates.label(date, seed)}$_kDateGap${n.previewText}',
      onTap: () => _openNote(n.title.trim(), n.list, numbered: false, boldTitle: false, date: date),
    );
  }

  _Row _templateRow(int index, DateTime date, _Dates dates) {
    final template = appSettings.selectedTemplates[index];
    final list = index < widget.myList.length ? widget.myList[index] : <String>[];
    final body = list.asMap().entries.map((e) => _numbered(e.key, e.value)).join('\n');
    return _Row(
      id: 'template_$index',
      title: template.title,
      subtitle: '${dates.label(date, template.title + body)}$_kDateGap${list.isNotEmpty ? _numbered(0, list[0]) : ''}',
      onTap: () => _openNote(template.title, list, numbered: true, boldTitle: true, date: date),
    );
  }

  /// Секции списка. Логику фокуса не менять: первые 2 выбранных шаблона —
  /// в «Закреплено» после самой свежей закреплённой заметки, с датой на
  /// день раньше неё; остальные шаблоны — вторыми в самой свежей группе.
  List<_Section> _buildSections(_Dates dates) {
    final currentYear = appSettings.currentFakeYear;

    // Обычные (не закреплённые) фейковые заметки; будущие годы не показываем.
    var fakeAll = appSettings.fakeNotes.where((n) => !n.pinned).toList();
    if (fakeAll.isEmpty && appSettings.fakeNotes.isEmpty) {
      fakeAll = kBaseFakeNotes.where((n) => !n.pinned).toList();
    }
    fakeAll = fakeAll.where((n) => n.year <= currentYear).toList()..sort((a, b) => b.sortKey.compareTo(a.sortKey));

    // Дата для шаблонов после второго: как у самой свежей заметки.
    final DateTime templateDate = fakeAll.isNotEmpty
        ? DateTime(fakeAll.first.year, fakeAll.first.month, fakeAll.first.day)
        : DateTime(currentYear, 1, 10);

    final sections = <_Section>[];

    // Закреплено.
    final pinnedFakes = appSettings.fakeNotes.where((n) => n.pinned && n.year <= currentYear).toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
    final pinnedTemplateDate = pinnedFakes.isNotEmpty
        ? DateTime(pinnedFakes.first.year, pinnedFakes.first.month, pinnedFakes.first.day)
            .subtract(const Duration(days: 1))
        : templateDate;
    final pinned = <_Row>[
      if (pinnedFakes.isNotEmpty) _fakeRow(pinnedFakes.first, dates),
      for (var i = 0; i < appSettings.selectedTemplates.length && i < 2; i++)
        _templateRow(i, pinnedTemplateDate, dates),
      for (final n in pinnedFakes.skip(1)) _fakeRow(n, dates),
    ];
    if (pinned.isNotEmpty) sections.add(_Section('Закреплено', pinned, pinned: true));

    // Обычные заметки по группам.
    final entries = <({DateTime date, _Row row})>[
      for (final n in fakeAll) (date: DateTime(n.year, n.month, n.day), row: _fakeRow(n, dates)),
    ];
    final extraTemplates = <({DateTime date, _Row row})>[
      for (var i = 2; i < appSettings.selectedTemplates.length; i++)
        (date: templateDate, row: _templateRow(i, templateDate, dates)),
    ];
    entries.insertAll(math.min(1, entries.length), extraTemplates);

    final grouped = <_Section>[];
    for (final e in entries) {
      final title = dates.group(e.date);
      if (grouped.isEmpty || grouped.last.title != title) grouped.add(_Section(title, []));
      grouped.last.rows.add(e.row);
    }

    // Новые заметки этого сеанса — сверху «Сегодня».
    if (_sessionNotes.isNotEmpty) {
      final rows = [
        for (final n in _sessionNotes)
          _Row(
            id: n.id,
            title: n.title,
            subtitle: n.subtitle,
            onTap: () => _editSessionNote(n),
          )..vanishing = n.vanishing,
      ];
      if (grouped.isNotEmpty && grouped.first.title == 'Сегодня') {
        grouped.first.rows.insertAll(0, rows);
      } else {
        grouped.insert(0, _Section('Сегодня', rows));
      }
    }

    sections.addAll(grouped);
    return sections;
  }

  void _showMenu() {
    final box = _moreKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    showNotesMenu(context, anchor: anchor, items: const [
      NotesMenuItem(CupertinoIcons.square_grid_2x2, 'Показать как галерею', dividerAfter: true),
      NotesMenuItem(CupertinoIcons.checkmark_circle, 'Выбрать заметки'),
      NotesMenuItem(CupertinoIcons.arrow_up_arrow_down, 'Сортировка',
          subtitle: 'По умолчанию (дата изменения)', chevron: true),
      NotesMenuItem(CupertinoIcons.calendar, 'Группировать по дате',
          subtitle: 'По умолчанию (включено)', chevron: true),
      NotesMenuItem(CupertinoIcons.paperclip, 'Просмотреть вложения'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final dates = _Dates(appSettings.currentFakeYear);
    final sections = _buildSections(dates);
    final total = sections.fold<int>(0, (s, sec) => s + sec.rows.length);
    final pad = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final bottom = _bottomInset(context);

    final content = <Widget>[];
    for (final s in sections) {
      content.add(_SectionView(
        key: ValueKey('section_${s.title}'),
        section: s,
        first: content.isEmpty,
        pinnedAnim: s.pinned ? _pinnedAnim : null,
        pinnedExpanded: _pinnedExpanded,
        onHeaderTap: s.pinned ? _togglePinned : null,
        onVanished: _removeSessionNote,
      ));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _darkStatusBar,
      child: CoveredParallax(
        child: ColoredBox(
          color: _bg,
          child: Stack(
            children: [
              CupertinoScrollbar(
                controller: _scroll,
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  slivers: [
                    // Большой заголовок: верх заглавной «З» — y 119.
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(_cardMargin, pad.top + 61.5, _cardMargin, 0),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Заметки',
                                style: TextStyle(
                                    fontSize: _largeTitleSize,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                    color: _label)),
                            Text(_notesCount(total),
                                style: const TextStyle(fontSize: _countSize, height: 1.2, color: _secondary)),
                          ],
                        ),
                      ),
                    ),
                    SliverList(delegate: SliverChildListDelegate(content)),
                    SliverToBoxAdapter(child: SizedBox(height: bottom + _bottomHeight + 24)),
                  ],
                ),
              ),
              // Край прокрутки: светлая матовая полоса до y≈100, пока под ней контент.
              _ScrollEdge(color: const Color(0xFFF9F8FE), height: pad.top + 54, scroll: _scroll),
              // Свёрнутый заголовок по центру.
              Positioned(
                top: pad.top,
                left: 80,
                right: 80,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _scroll,
                    builder: (context, _) {
                      final off = _scroll.hasClients ? _scroll.offset : 0.0;
                      final t = ((off - 45) / 22).clamp(0.0, 1.0);
                      return Opacity(
                        opacity: t,
                        child: Column(
                          children: [
                            const Text('Заметки',
                                style: TextStyle(
                                    fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: _label)),
                            const SizedBox(height: 1.8),
                            Text(_notesCount(total),
                                style: const TextStyle(fontSize: 17, height: 1.2, color: _secondary)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: pad.top,
                left: _topSideInset,
                child: _BackButton(onTap: () => Navigator.of(context).maybePop()),
              ),
              Positioned(
                top: pad.top,
                right: _topSideInset,
                child: GlassTap(
                  key: _moreKey,
                  onTap: _showMenu,
                  child: const GlassHero(
                    tag: _heroTopRight,
                    pill: GlassPill(
                      width: _topCircle,
                      height: _topCircle,
                      align: Alignment.centerRight,
                      child: Center(child: MoreDots()),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _bottomSideInset,
                bottom: bottom,
                child: GlassHero(
                  tag: _heroBottom,
                  pill: GlassPill(
                    width: width - 2 * _bottomSideInset - _bottomGap - _bottomHeight,
                    height: _bottomHeight,
                    align: Alignment.centerLeft,
                    child: const _SearchContent(),
                  ),
                ),
              ),
              Positioned(
                right: _bottomSideInset,
                bottom: bottom,
                child: _ComposeButton(onTap: _newNote),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Край прокрутки (scroll edge effect): под шапкой матовая светлая
/// полоса с размытием; у списка она проявляется, когда под неё
/// заезжает контент.
class _ScrollEdge extends StatelessWidget {
  const _ScrollEdge({required this.color, required this.height, this.scroll});

  final Color color;
  final double height;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final bar = ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.93), color.withValues(alpha: 0.93), color.withValues(alpha: 0)],
              stops: [0, (height - 8) / height, 1],
            ),
          ),
        ),
      ),
    );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: scroll == null
            ? bar
            : AnimatedBuilder(
                animation: scroll!,
                builder: (context, child) {
                  final off = scroll!.hasClients ? scroll!.offset : 0.0;
                  final t = (off / 16).clamp(0.0, 1.0);
                  return t == 0 ? const SizedBox.shrink() : Opacity(opacity: t, child: child);
                },
                child: bar,
              ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassTap(
      onTap: onTap,
      child: const GlassHero(
        tag: _heroBack,
        pill: GlassPill(
          width: _topCircle,
          height: _topCircle,
          child: Padding(padding: EdgeInsets.only(right: 2), child: Center(child: BackChevron())),
        ),
      ),
    );
  }
}

class _ComposeButton extends StatelessWidget {
  const _ComposeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassTap(
      onTap: onTap,
      child: const GlassHero(
        tag: _heroCompose,
        pill: GlassPill(
          width: _bottomHeight,
          height: _bottomHeight,
          child: Center(child: GlassIcon(CupertinoIcons.square_pencil, size: 27)),
        ),
      ),
    );
  }
}

class _SearchContent extends StatelessWidget {
  const _SearchContent();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SizedBox(width: 15),
        GlassIcon(CupertinoIcons.search, size: 23),
        SizedBox(width: 8),
        Expanded(
          child: Text('Поиск',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(fontSize: 19, height: 1.2, color: _secondary)),
        ),
        GlassIcon(CupertinoIcons.mic, size: 23),
        SizedBox(width: 15),
      ],
    );
  }
}

/// Секция: заголовок и белая карточка со строками.
class _SectionView extends StatelessWidget {
  const _SectionView({
    super.key,
    required this.section,
    required this.onVanished,
    this.first = false,
    this.pinnedAnim,
    this.pinnedExpanded = true,
    this.onHeaderTap,
  });

  final _Section section;

  /// Первая секция стоит под счётчиком заметок, остальные — под карточкой.
  final bool first;
  final Animation<double>? pinnedAnim;
  final bool pinnedExpanded;
  final VoidCallback? onHeaderTap;
  final void Function(String id) onVanished;

  @override
  Widget build(BuildContext context) {
    // Секция из одной исчезающей заметки уходит целиком, с заголовком.
    final allVanishing = section.rows.every((r) => r.vanishing);
    Widget header = Padding(
      // Между карточками: 27.5 pt до заголовка и 11.5 pt после него.
      padding: EdgeInsets.fromLTRB(_cardMargin, first ? 17 : 27.5, 36, 9.9),
      child: Row(
        children: [
          Expanded(
            child: Text(section.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: _sectionSize, height: 1.2, fontWeight: FontWeight.w700, color: _label)),
          ),
          if (pinnedAnim != null)
            AnimatedBuilder(
              animation: pinnedAnim!,
              builder: (context, _) => Transform.rotate(
                angle: -math.pi / 2 * (1 - pinnedAnim!.value),
                child: const Icon(CupertinoIcons.chevron_down, size: 18, color: _chevronGrey),
              ),
            ),
        ],
      ),
    );
    if (onHeaderTap != null) {
      header = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onHeaderTap, child: header);
    }

    final rows = <Widget>[];
    for (var i = 0; i < section.rows.length; i++) {
      final row = section.rows[i];
      Widget tile = _NoteRowTile(
        key: ValueKey(row.id),
        row: row,
        showDivider: i < section.rows.length - 1,
      );
      if (row.vanishing && !allVanishing) {
        tile = _Vanish(key: ValueKey('vanish_${row.id}'), onDone: () => onVanished(row.id), child: tile);
      }
      rows.add(tile);
    }

    Widget card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: _cardMargin),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_cardRadius),
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Column(mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ),
    );

    if (pinnedAnim != null) {
      card = AnimatedBuilder(
        animation: pinnedAnim!,
        child: card,
        builder: (context, child) {
          final t = pinnedAnim!.value;
          if (t == 0) return const SizedBox(width: double.infinity);
          return ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: t,
              child: Opacity(opacity: Curves.easeIn.transform(t), child: child),
            ),
          );
        },
      );
    }

    Widget result = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [header, card],
    );
    if (allVanishing) {
      final id = section.rows.first.id;
      result = _Vanish(
        key: ValueKey('vanish_$id'),
        onDone: () {
          for (final r in section.rows) {
            onVanished(r.id);
          }
        },
        child: result,
      );
    }
    return result;
  }
}

/// Строка заметки: подсветка при нажатии держится, пока заметка открыта,
/// и плавно гаснет после возврата — как в iOS.
class _NoteRowTile extends StatefulWidget {
  const _NoteRowTile({super.key, required this.row, required this.showDivider});

  final _Row row;
  final bool showDivider;

  @override
  State<_NoteRowTile> createState() => _NoteRowTileState();
}

class _NoteRowTileState extends State<_NoteRowTile> {
  bool _highlighted = false;
  bool _open = false;

  Future<void> _tap() async {
    setState(() {
      _highlighted = true;
      _open = true;
    });
    await widget.row.onTap();
    if (!mounted) return;
    setState(() {
      _highlighted = false;
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _highlighted = true),
      onTapCancel: () {
        if (!_open) setState(() => _highlighted = false);
      },
      onTap: _tap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: _highlighted ? 0 : 350),
        color: _highlighted ? _rowHighlight : const Color(0x00FFFFFF),
        height: _rowHeight,
        child: Stack(
          children: [
            Positioned(
              left: _textInset,
              right: 20,
              top: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: _rowTitleSize, height: 1.2, fontWeight: FontWeight.w600, color: _label)),
                  const SizedBox(height: 3.4),
                  Text(row.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: _rowSubtitleSize, height: 1.2, color: _secondary)),
                ],
              ),
            ),
            if (widget.showDivider)
              Positioned(
                left: _textInset,
                right: _dividerRightInset,
                bottom: 0,
                height: 1,
                child: const ColoredBox(color: _divider),
              ),
          ],
        ),
      ),
    );
  }
}

/// Сворачивает и растворяет содержимое, затем сообщает [onDone].
class _Vanish extends StatefulWidget {
  const _Vanish({super.key, required this.child, required this.onDone});

  final Widget child;
  final VoidCallback onDone;

  @override
  State<_Vanish> createState() => _VanishState();
}

class _VanishState extends State<_Vanish> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 340))..forward();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = 1 - Curves.easeInOutCubic.transform(_c.value);
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t,
            child: Opacity(opacity: t, child: child),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Открытая заметка
// ─────────────────────────────────────────────

class NoteDetailScreen extends StatelessWidget {
  final String noteTitle;
  final List<String> myList;
  final bool numbered;

  /// Заголовок жирным (как у шаблонов «100 продуктов»). Иначе первая
  /// строка — обычным текстом, как у заметок в эталоне.
  final bool boldTitle;

  /// Дата над текстом; без неё строки с датой нет.
  final DateTime? date;

  /// «Новая заметка» из нижнего правого угла.
  final VoidCallback? onCompose;

  const NoteDetailScreen({
    super.key,
    required this.noteTitle,
    required this.myList,
    required this.numbered,
    this.boldTitle = true,
    this.date,
    this.onCompose,
  });

  @override
  Widget build(BuildContext context) {
    final body = numbered
        ? myList.asMap().entries.map((e) => _numbered(e.key, e.value)).join('\n')
        : myList.join('\n');
    final title = noteTitle.trim();
    const bodyStyle = TextStyle(fontSize: _noteBodySize, height: _noteBodyHeight, color: _noteText);

    final children = <Widget>[
      SizedBox(
        height: _noteDateBlock,
        child: date == null
            ? null
            : Center(
                child: Text(
                  _noteDateLabel(date!, noteTitle + body),
                  maxLines: 1,
                  style: const TextStyle(fontSize: _noteDateSize, height: 1.2, color: _secondary),
                ),
              ),
      ),
      if (title.isNotEmpty && boldTitle) ...[
        const SizedBox(height: 10.8),
        Text(title,
            style: const TextStyle(fontSize: _noteTitleSize, height: 1.2, fontWeight: FontWeight.w700, color: _noteText)),
        if (body.isNotEmpty) const SizedBox(height: 37.6),
        if (body.isNotEmpty) Text(body, style: bodyStyle),
      ] else ...[
        const SizedBox(height: 9),
        Text([if (title.isNotEmpty) title, if (body.isNotEmpty) body].join('\n'), style: bodyStyle),
      ],
    ];

    return _NotePage(
      onCompose: onCompose,
      topRight: const GlassHero(
        tag: _heroTopRight,
        pill: GlassPill(
          width: _detailCapsuleWidth,
          height: _topCircle,
          align: Alignment.centerRight,
          child: _ShareMoreContent(),
        ),
      ),
      builder: (context, viewport) => _RevealDateScroll(
        viewport: viewport,
        child: Padding(
          padding: EdgeInsets.fromLTRB(_noteSideInset, MediaQuery.paddingOf(context).top + 52, _noteSideInset, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ),
    );
  }
}

/// Прокрутка заметки: при открытии дата спрятана под шапкой (сдвиг
/// [_noteDateBlock]); если потянуть вниз — она появляется и остаётся.
class _RevealDateScroll extends StatefulWidget {
  const _RevealDateScroll({required this.viewport, required this.child});

  final Size viewport;
  final Widget child;

  @override
  State<_RevealDateScroll> createState() => _RevealDateScrollState();
}

class _RevealDateScrollState extends State<_RevealDateScroll> {
  final ScrollController _c = ScrollController(initialScrollOffset: _noteDateBlock);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = _bottomInset(context) + _bottomHeight + 24;
    return CupertinoScrollbar(
      controller: _c,
      child: SingleChildScrollView(
        controller: _c,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.viewport.height + _noteDateBlock),
          child: Padding(padding: EdgeInsets.only(bottom: bottom), child: widget.child),
        ),
      ),
    );
  }
}

class _ShareMoreContent extends StatelessWidget {
  const _ShareMoreContent({this.shareEnabled = true});

  final bool shareEnabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 17),
        GlassIcon(CupertinoIcons.share, size: 24, color: shareEnabled ? kGlassIconColor : const Color(0xFFB8B8BC)),
        const Spacer(),
        const MoreDots(),
        const SizedBox(width: 16),
      ],
    );
  }
}

/// Общая рамка экрана заметки: белый фон, шапка с «назад» и капсулой
/// справа, внизу — тулбар и «новая заметка» (или панель над клавиатурой).
class _NotePage extends StatelessWidget {
  const _NotePage({
    required this.topRight,
    required this.builder,
    this.onCompose,
    this.topRightOffset = 0,
    this.extraTop,
    this.keyboardBar,
  });

  final Widget topRight;

  /// Отступ капсулы справа (у новой заметки справа ещё кнопка «Готово»).
  final double topRightOffset;
  final Widget? extraTop;
  final Widget Function(BuildContext context, Size viewport) builder;
  final VoidCallback? onCompose;

  /// Панель над клавиатурой (у новой заметки, пока открыта клавиатура).
  final Widget? keyboardBar;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final bottom = _bottomInset(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _darkStatusBar,
      child: CoveredParallax(
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: LayoutBuilder(builder: (context, c) {
            return Stack(
              children: [
                Positioned.fill(child: builder(context, c.biggest)),
                _ScrollEdge(color: const Color(0xFFFFFFFF), height: pad.top + 54),
                Positioned(
                  top: pad.top,
                  left: _topSideInset,
                  child: _BackButton(onTap: () => Navigator.of(context).maybePop()),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 380),
                  curve: const CriticallyDampedSpringCurve(8),
                  top: pad.top,
                  right: _topSideInset + topRightOffset,
                  child: topRight,
                ),
                if (extraTop != null) Positioned(top: pad.top, right: _topSideInset, child: extraTop!),
                if (keyboardBar != null && keyboard > 0)
                  Positioned(left: 8, right: 8, bottom: keyboard + 8, child: keyboardBar!)
                else ...[
                  Positioned(
                    left: _bottomSideInset,
                    bottom: bottom,
                    child: const GlassHero(
                      tag: _heroBottom,
                      pill: GlassPill(
                        width: _toolbarWidth,
                        height: _bottomHeight,
                        align: Alignment.centerLeft,
                        child: _ToolbarContent(),
                      ),
                    ),
                  ),
                  Positioned(
                    right: _bottomSideInset,
                    bottom: bottom,
                    child: _ComposeButton(onTap: onCompose ?? () {}),
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// Тулбар заметки: чек-лист, скрепка, разметка (центры 32 / 94 / 156 pt).
class _ToolbarContent extends StatelessWidget {
  const _ToolbarContent();

  @override
  Widget build(BuildContext context) {
    Widget at(double cx, Widget icon) => Positioned(left: cx - 15, top: 0, bottom: 0, width: 30, child: Center(child: icon));
    return Stack(
      children: [
        at(32, const ChecklistIcon()),
        at(94, const GlassIcon(CupertinoIcons.paperclip, size: 26)),
        at(156, const MarkupIcon()),
      ],
    );
  }
}

/// Значок чек-листа: кружок с галочкой и пустой кружок, рядом черточки.
class ChecklistIcon extends StatelessWidget {
  const ChecklistIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(27, 22), painter: _ChecklistPainter());
}

class _ChecklistPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = kGlassIconColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    const r = 4.6;
    final top = Offset(r + 1, r + 1);
    final bottom = Offset(r + 1, size.height - r - 1);
    canvas.drawCircle(top, r, Paint()..color = kGlassIconColor);
    final check = Path()
      ..moveTo(top.dx - 2.3, top.dy + 0.1)
      ..lineTo(top.dx - 0.6, top.dy + 1.8)
      ..lineTo(top.dx + 2.4, top.dy - 1.8);
    canvas.drawPath(
        check,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(bottom, r, stroke);
    canvas.drawLine(Offset(2 * r + 6, top.dy), Offset(size.width - 1, top.dy), stroke);
    canvas.drawLine(Offset(2 * r + 6, bottom.dy), Offset(size.width - 1, bottom.dy), stroke);
  }

  @override
  bool shouldRepaint(_ChecklistPainter old) => false;
}

/// Значок разметки: перо в круге.
class MarkupIcon extends StatelessWidget {
  const MarkupIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(25, 25), painter: _MarkupPainter());
}

class _MarkupPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = kGlassIconColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    canvas.drawCircle(c, r, p);
    // Перо: остриё вверху, книзу расширяется до круга.
    final nib = Path()
      ..moveTo(c.dx, c.dy - r * 0.62)
      ..lineTo(c.dx + r * 0.42, c.dy + r * 0.28)
      ..lineTo(c.dx + r * 0.42, c.dy + r * 0.93)
      ..moveTo(c.dx, c.dy - r * 0.62)
      ..lineTo(c.dx - r * 0.42, c.dy + r * 0.28)
      ..lineTo(c.dx - r * 0.42, c.dy + r * 0.93)
      ..moveTo(c.dx - r * 0.42, c.dy + r * 0.28)
      ..lineTo(c.dx + r * 0.42, c.dy + r * 0.28);
    canvas.drawPath(nib, p);
    canvas.drawCircle(Offset(c.dx, c.dy - r * 0.05), 1.3, Paint()..color = kGlassIconColor);
  }

  @override
  bool shouldRepaint(_MarkupPainter old) => false;
}

// ─────────────────────────────────────────────
// Новая заметка
// ─────────────────────────────────────────────

/// Первая строка новой заметки — заголовком, как в iOS.
class _TitleFirstLineController extends TextEditingController {
  _TitleFirstLineController.fromValue(super.value) : super.fromValue();

  static const TextStyle title =
      TextStyle(fontSize: _noteTitleSize, height: 1.2, fontWeight: FontWeight.w700, color: _noteText);

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final nl = text.indexOf('\n');
    if (nl < 0) return TextSpan(style: style, children: [TextSpan(text: text, style: title)]);
    return TextSpan(style: style, children: [
      TextSpan(text: text.substring(0, nl), style: title),
      TextSpan(text: text.substring(nl)),
    ]);
  }
}

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, required this.controller, this.onCompose});

  /// Текст заметки; его читает список после возврата.
  final TextEditingController controller;
  final VoidCallback? onCompose;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final _TitleFirstLineController _text = _TitleFirstLineController.fromValue(widget.controller.value);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      widget.controller.value = _text.value;
      setState(() {});
    });
    _focus.addListener(() => setState(() {}));
    // Клавиатура открывается после того, как экран выехал.
    if (widget.controller.text.isEmpty) {
      Future<void>.delayed(NotesPageRoute.duration * 0.5, () {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = _focus.hasFocus;
    final pad = MediaQuery.paddingOf(context);
    return _NotePage(
      onCompose: widget.onCompose,
      topRightOffset: editing ? _topCircle + 12 : 0,
      topRight: GlassHero(
        tag: _heroTopRight,
        pill: GlassPill(
          width: _detailCapsuleWidth - 4,
          height: _topCircle,
          align: Alignment.centerRight,
          child: _ShareMoreContent(shareEnabled: _text.text.trim().isNotEmpty),
        ),
      ),
      extraTop: AnimatedScale(
        scale: editing ? 1 : 0.4,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: editing ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: IgnorePointer(
            ignoring: !editing,
            child: GlassTap(
              onTap: () => _focus.unfocus(),
              child: const GlassPill(
                width: _topCircle,
                height: _topCircle,
                tint: kNotesGold,
                child: Center(child: Icon(CupertinoIcons.checkmark_alt, size: 28, color: Color(0xFFFFFFFF))),
              ),
            ),
          ),
        ),
      ),
      keyboardBar: editing ? const _KeyboardBar() : null,
      builder: (context, viewport) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => _focus.requestFocus(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(_noteSideInset - 1, pad.top + 63, _noteSideInset, 0),
          child: CupertinoTextField(
            controller: _text,
            focusNode: _focus,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            cursorColor: kNotesGold,
            cursorWidth: 2.4,
            padding: EdgeInsets.zero,
            decoration: null,
            style: const TextStyle(fontSize: _noteBodySize, height: _noteBodyHeight, color: _noteText),
          ),
        ),
      ),
    );
  }
}

/// Панель над клавиатурой: Aa, чек-лист, таблица, скрепка, разметка.
class _KeyboardBar extends StatelessWidget {
  const _KeyboardBar();

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width - 16;
    return GlassPill(
      width: w,
      height: _bottomHeight,
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Text('Aa', style: TextStyle(fontSize: 22, height: 1.1, color: kGlassIconColor)),
          ChecklistIcon(),
          GlassIcon(CupertinoIcons.table, size: 26),
          GlassIcon(CupertinoIcons.paperclip, size: 26),
          MarkupIcon(),
        ],
      ),
    );
  }
}
