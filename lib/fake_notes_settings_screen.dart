import 'package:flutter/cupertino.dart';
import 'app_settings.dart';
import 'fake_notes_defaults.dart';

class FakeNoteEditResult {
  final FakeNoteSettings? updated;
  final String? deletedId;

  const FakeNoteEditResult._({this.updated, this.deletedId});

  factory FakeNoteEditResult.updated(FakeNoteSettings note) => FakeNoteEditResult._(updated: note);
  factory FakeNoteEditResult.deleted(String id) => FakeNoteEditResult._(deletedId: id);
}

class FakeNotesSettingsScreen extends StatefulWidget {
  final AppSettings appSettings;
  const FakeNotesSettingsScreen(this.appSettings, {super.key});

  @override
  State<FakeNotesSettingsScreen> createState() => _FakeNotesSettingsScreenState();
}

class _FakeNotesSettingsScreenState extends State<FakeNotesSettingsScreen> {
  bool _futureWarnShown = false;

  @override
  void initState() {
    super.initState();
    widget.appSettings.loadSettings().then((_) {
      if (!mounted) return;
      setState(() {});
      _maybeWarnAboutFutureNotes();
    });
  }

  void _maybeWarnAboutFutureNotes() {
    if (_futureWarnShown) return;

    final currentYear = widget.appSettings.currentFakeYear;
    final hasFuture = widget.appSettings.fakeNotes.any((n) => n.year > currentYear);

    if (!hasFuture) return;

    _futureWarnShown = true;
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: const Text('Попередження'),
        content: Text(
          'У фейкових нотатках є нотатки з роком пізніше, ніж “Текущий год” ($currentYear).\n'
              'Вони підсвічуються червоним і не показуються у списку нотаток.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  int _sortKey(FakeNoteSettings n) => DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;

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

  void _pickCurrentYear() {
    final years = List<int>.generate(11, (i) => DateTime.now().year - 5 + i);
    int tempIndex = years.indexOf(widget.appSettings.currentFakeYear);
    if (tempIndex < 0) tempIndex = 5;

    showCupertinoModalPopup(
      context: context,
      builder: (_) {
        return _BottomPickerShell(
          titleLeft: 'Відміна',
          titleRight: 'Готово',
          onLeft: () => Navigator.of(context).pop(),
          onRight: () async {
            final year = years[tempIndex];
            await widget.appSettings.setCurrentFakeYear(year);
            if (!mounted) return;
            setState(() {});
            _maybeWarnAboutFutureNotes();
            Navigator.of(context).pop();
          },
          child: CupertinoPicker(
            itemExtent: 36,
            scrollController: FixedExtentScrollController(initialItem: tempIndex),
            onSelectedItemChanged: (i) => tempIndex = i,
            children: [for (final y in years) Center(child: Text('$y'))],
          ),
        );
      },
    );
  }

  Future<void> _openEditor(FakeNoteSettings note, {required bool isNew}) async {
    final result = await Navigator.of(context).push<FakeNoteEditResult>(
      CupertinoPageRoute(
        builder: (_) => FakeNoteEditScreen(
          note: note,
          isNew: isNew,
          currentYear: widget.appSettings.currentFakeYear,
        ),
      ),
    );

    if (result == null) return;

    if (result.deletedId != null) {
      await widget.appSettings.deleteFakeNote(result.deletedId!);
      if (!mounted) return;
      setState(() {});
      _maybeWarnAboutFutureNotes();
      return;
    }

    if (result.updated != null) {
      if (isNew) {
        await widget.appSettings.addFakeNote(result.updated!);
      } else {
        await widget.appSettings.updateFakeNote(result.updated!);
      }
      if (!mounted) return;
      setState(() {});
      _maybeWarnAboutFutureNotes();
    }
  }

  Widget _noteTile(FakeNoteSettings note, {required bool isFuture}) {
    final titleStyle = TextStyle(
      color: isFuture ? CupertinoColors.destructiveRed : CupertinoColors.label,
      fontWeight: FontWeight.w600,
    );
    final subtitleStyle = TextStyle(
      color: isFuture ? CupertinoColors.destructiveRed.withOpacity(0.9) : CupertinoColors.secondaryLabel,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(8),
        border: isFuture ? Border.all(color: CupertinoColors.destructiveRed.withOpacity(0.6), width: 1) : null,
      ),
      child: CupertinoListTile(
        title: Text(note.displayTitle, style: titleStyle),
        subtitle: Text(note.displaySubtitle, style: subtitleStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(CupertinoIcons.chevron_forward),
        onTap: () => _openEditor(note, isNew: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = widget.appSettings.currentFakeYear;

    final all = List<FakeNoteSettings>.from(widget.appSettings.fakeNotes);

    // ✅ pinned: НЕ будущие сверху, будущие снизу (внутри групп — новые выше)
    final pinnedAll = all.where((n) => n.pinned).toList();
    final others = all.where((n) => !n.pinned).toList();

    final pinnedNonFuture = pinnedAll.where((n) => n.year <= currentYear).toList()
      ..sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));

    final pinnedFuture = pinnedAll.where((n) => n.year > currentYear).toList()
      ..sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));

    final pinned = <FakeNoteSettings>[...pinnedNonFuture, ...pinnedFuture];

    final futureNotes = <FakeNoteSettings>[];
    final currentYearByMonth = <int, List<FakeNoteSettings>>{};
    final otherYears = <int, List<FakeNoteSettings>>{};

    for (final n in others) {
      if (n.year > currentYear) {
        futureNotes.add(n);
      } else if (n.year == currentYear) {
        currentYearByMonth.putIfAbsent(n.month, () => []).add(n);
      } else {
        otherYears.putIfAbsent(n.year, () => []).add(n);
      }
    }

    // сортировки (новое выше)
    futureNotes.sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));

    for (final m in currentYearByMonth.keys) {
      currentYearByMonth[m]!.sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));
    }
    for (final y in otherYears.keys) {
      otherYears[y]!.sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));
    }

    final monthsSortedDesc = currentYearByMonth.keys.toList()..sort((a, b) => b.compareTo(a));
    final yearsSortedDesc = otherYears.keys.toList()..sort((a, b) => b.compareTo(a));

    int? maxYearWithNotes;
    for (final n in others) {
      maxYearWithNotes = (maxYearWithNotes == null) ? n.year : (n.year > maxYearWithNotes! ? n.year : maxYearWithNotes);
    }

    final bool hasCurrentYearMonths = monthsSortedDesc.isNotEmpty;

    final id = widget.appSettings.generateFakeNoteId();

    final bool showPinnedTemplateHint = widget.appSettings.selectedTemplates.isNotEmpty;
    final bool showAfter2TemplateHint = widget.appSettings.selectedTemplates.length > 2;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text("Фейкові нотатки"),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: () async {
            final confirm = await showCupertinoDialog<bool>(
              context: context,
              builder: (_) => CupertinoAlertDialog(
                title: const Text('Скинути фейкові нотатки?'),
                content: const Text('Усі зміни будуть втрачені та замінені базовими нотатками.'),
                actions: [
                  CupertinoDialogAction(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Відміна'),
                  ),
                  CupertinoDialogAction(
                    isDestructiveAction: true,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Скинути'),
                  ),
                ],
              ),
            );

            if (confirm == true) {
              await widget.appSettings.resetFakeNotesToBase();
              if (!mounted) return;
              setState(() {});
              _maybeWarnAboutFutureNotes();
            }
          },
          child: const Text("Скинути"),
        ),
      ),
      child: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              children: [
                // current year selector
                Container(
                  decoration: BoxDecoration(
                    color: CupertinoColors.systemGrey6,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: CupertinoListTile(
                    title: const Text('Текущий год'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$currentYear', style: const TextStyle(color: CupertinoColors.secondaryLabel)),
                        const SizedBox(width: 6),
                        const Icon(CupertinoIcons.chevron_forward, color: CupertinoColors.secondaryLabel),
                      ],
                    ),
                    onTap: _pickCurrentYear,
                  ),
                ),
                const SizedBox(height: 16),

                // ✅ Закреплено — показываем ВСЕГДА, чтобы место не исчезало
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('Закреплено', style: TextStyle(fontSize: 16, color: CupertinoColors.secondaryLabel)),
                ),
                if (pinned.isNotEmpty) ...[
                  _noteTile(pinned.first, isFuture: pinned.first.year > currentYear),
                  if (showPinnedTemplateHint)
                    const _TemplateHintTile(text: 'Ваши 2 выбранных шаблона будут здесь (после первой закреплённой)'),
                  if (pinned.length > 1)
                    for (int i = 1; i < pinned.length; i++) _noteTile(pinned[i], isFuture: pinned[i].year > currentYear),
                ] else ...[
                  if (showPinnedTemplateHint)
                    const _TemplateHintTile(text: 'Ваши 2 выбранных шаблона будут здесь (в закреплённых)'),
                ],
                const SizedBox(height: 12),

                // ✅ Текущий год / fallback как в NotesScreen
                if (hasCurrentYearMonths) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text('Текущий год', style: TextStyle(fontSize: 16, color: CupertinoColors.secondaryLabel)),
                  ),
                  for (int mi = 0; mi < monthsSortedDesc.length; mi++) ...[
                    Builder(
                      builder: (_) {
                        final m = monthsSortedDesc[mi];
                        final monthList = currentYearByMonth[m] ?? const <FakeNoteSettings>[];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8, top: 10),
                              child: Text(_monthNameRu(m), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                            ),

                            if (monthList.isNotEmpty) _noteTile(monthList.first, isFuture: false),

                            if (mi == 0 && showAfter2TemplateHint)
                              const _TemplateHintTile(
                                text: 'Остальные выбранные шаблоны будут здесь (после 2-х, в самом свежем месяце)',
                              ),

                            if (monthList.length > 1)
                              for (int i = 1; i < monthList.length; i++) _noteTile(monthList[i], isFuture: false),
                          ],
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                ] else if (showAfter2TemplateHint) ...[
                  if (maxYearWithNotes != null &&
                      otherYears[maxYearWithNotes!] != null &&
                      otherYears[maxYearWithNotes!]!.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 10),
                      child: Text('$maxYearWithNotes', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    ),
                    _noteTile(otherYears[maxYearWithNotes!]!.first, isFuture: false),
                    const _TemplateHintTile(
                      text: 'Остальные выбранные шаблоны будут здесь (после 2-х, в самом свежем доступном году)',
                    ),
                    for (int i = 1; i < otherYears[maxYearWithNotes!]!.length; i++)
                      _noteTile(otherYears[maxYearWithNotes!]![i], isFuture: false),
                    const SizedBox(height: 8),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.only(left: 4, bottom: 8, top: 10),
                      child: Text('Январь', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    ),
                    const _TemplateHintTile(
                      text: 'Остальные выбранные шаблоны будут здесь (после 2-х, если нет других заметок)',
                    ),
                    const SizedBox(height: 8),
                  ],
                ],

                // other years
                for (final y in yearsSortedDesc) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 10),
                    child: Text('$y', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  ),
                  for (final n in otherYears[y]!) _noteTile(n, isFuture: false),
                ],

                // future notes
                if (futureNotes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8, top: 10),
                    child: Text(
                      'Будущие',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: CupertinoColors.destructiveRed),
                    ),
                  ),
                  for (final n in futureNotes) _noteTile(n, isFuture: true),
                ],
              ],
            ),
          ),

          // bottom add
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: CupertinoColors.separator, width: 0.3)),
                color: CupertinoColors.systemGrey6,
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      const Spacer(),
                      CupertinoButton(
                        onPressed: () => _openEditor(
                          FakeNoteSettings.empty(id, year: widget.appSettings.currentFakeYear),
                          isNew: true,
                        ),
                        child: const Icon(CupertinoIcons.add, size: 28, color: CupertinoColors.activeBlue),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _TemplateHintTile extends StatelessWidget {
  final String text;
  const _TemplateHintTile({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: CupertinoColors.systemGreen.withOpacity(0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: CupertinoColors.systemGreen.withOpacity(0.55),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(CupertinoIcons.info_circle_fill, color: CupertinoColors.systemGreen, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.systemGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ─────────────────────────────
/// EDIT SCREEN (title + date wheel + list + preview refresh + delete + pinned switch)
/// ─────────────────────────────
class FakeNoteEditScreen extends StatefulWidget {
  final FakeNoteSettings note;
  final bool isNew;
  final int currentYear;

  const FakeNoteEditScreen({
    super.key,
    required this.note,
    required this.isNew,
    required this.currentYear,
  });

  @override
  State<FakeNoteEditScreen> createState() => _FakeNoteEditScreenState();
}

class _FakeNoteEditScreenState extends State<FakeNoteEditScreen> {
  late final TextEditingController titleController;
  late final TextEditingController listController;

  late int _year;
  late int _month;
  late int _day;

  late bool _pinned;

  FakeNoteSettings? _preview;

  @override
  void initState() {
    super.initState();
    titleController = TextEditingController(text: widget.note.title);
    listController = TextEditingController(text: widget.note.list.join('\n'));

    _year = widget.note.year;
    _month = widget.note.month;
    _day = widget.note.day;

    _pinned = widget.note.pinned;

    _preview = widget.note.copyWith(
      title: titleController.text.trim(),
      list: _previewList(),
      year: _year,
      month: _month,
      day: _day,
      pinned: _pinned,
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    listController.dispose();
    super.dispose();
  }

  int _daysInMonth(int year, int month) {
    final nextMonth = (month == 12) ? 1 : month + 1;
    final nextYear = (month == 12) ? year + 1 : year;
    final lastDayPrev = DateTime(nextYear, nextMonth, 1).subtract(const Duration(days: 1));
    return lastDayPrev.day;
  }

  List<String> _previewList() {
    return listController.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  void _refreshPreview() {
    setState(() {
      _preview = widget.note.copyWith(
        title: titleController.text.trim(),
        list: _previewList(),
        year: _year,
        month: _month,
        day: _day,
        pinned: _pinned,
      );
    });
  }

  void _pickDateWheel() {
    final years = List<int>.generate(11, (i) => widget.currentYear - 5 + i);

    int yearIndex = years.indexOf(_year);
    if (yearIndex < 0) yearIndex = 5;

    int monthIndex = (_month - 1).clamp(0, 11);
    int dayIndex = (_day - 1).clamp(0, 30);

    showCupertinoModalPopup(
      context: context,
      builder: (_) {
        return _BottomPickerShell(
          titleLeft: 'Відміна',
          titleRight: 'Готово',
          onLeft: () => Navigator.of(context).pop(),
          onRight: () {
            final y = years[yearIndex];
            final m = monthIndex + 1;
            final maxD = _daysInMonth(y, m);
            final d = (dayIndex + 1).clamp(1, maxD);

            setState(() {
              _year = y;
              _month = m;
              _day = d;
            });

            Navigator.of(context).pop();
          },
          child: Row(
            children: [
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: FixedExtentScrollController(initialItem: dayIndex),
                  onSelectedItemChanged: (i) => dayIndex = i,
                  children: List.generate(31, (i) => Center(child: Text('${i + 1}'))),
                ),
              ),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: FixedExtentScrollController(initialItem: monthIndex),
                  onSelectedItemChanged: (i) => monthIndex = i,
                  children: List.generate(12, (i) => Center(child: Text('${i + 1}'))),
                ),
              ),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 36,
                  scrollController: FixedExtentScrollController(initialItem: yearIndex),
                  onSelectedItemChanged: (i) => yearIndex = i,
                  children: [for (final y in years) Center(child: Text('$y'))],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String get _dateLabel {
    final dd = _day.toString().padLeft(2, '0');
    final mm = _month.toString().padLeft(2, '0');
    final yy = (_year % 100).toString().padLeft(2, '0');
    return '$dd.$mm.$yy';
  }

  FakeNoteSettings _buildUpdated() {
    return widget.note.copyWith(
      title: titleController.text.trim(),
      list: _previewList(),
      year: _year,
      month: _month,
      day: _day,
      pinned: _pinned,
    );
  }

  void _save() {
    Navigator.of(context).pop(FakeNoteEditResult.updated(_buildUpdated()));
  }

  Future<void> _delete() async {
    if (widget.isNew) return;

    final confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: const Text('Удалить заметку?'),
        content: const Text('Это действие нельзя отменить.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      Navigator.of(context).pop(FakeNoteEditResult.deleted(widget.note.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = !widget.isNew;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.isNew ? "Нова нотатка" : "Редагувати"),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Назад'),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: _save,
          child: const Text("Зберегти"),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              CupertinoTextField(
                controller: titleController,
                placeholder: "Назва (може бути порожня)",
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey6,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CupertinoListTile(
                  title: const Text('Дата'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_dateLabel, style: const TextStyle(color: CupertinoColors.secondaryLabel)),
                      const SizedBox(width: 6),
                      const Icon(CupertinoIcons.chevron_forward, color: CupertinoColors.secondaryLabel),
                    ],
                  ),
                  onTap: _pickDateWheel,
                ),
              ),

              const SizedBox(height: 12),

              Container(
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey6,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CupertinoTheme(
                  data: const CupertinoThemeData(
                    // убираем синюю "нажатую" подсветку
                    primaryColor: CupertinoColors.systemGreen,
                  ),
                  child: Builder(
                    builder: (context) {
                      return CupertinoListTile(
                        title: const Text('Закреплено'),
                        // делаем переключение только через Switch (без onTap у tile)
                        trailing: CupertinoSwitch(
                          value: _pinned,
                          // важно: activeColor, чтобы не тянулся синий
                          activeColor: CupertinoColors.systemGreen,
                          onChanged: (v) {
                            setState(() {
                              _pinned = v;
                            });
                            _refreshPreview();
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              CupertinoTextField(
                controller: listController,
                placeholder: "Текст (кожен рядок — пункт)",
                maxLines: null,
                padding: const EdgeInsets.all(12),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: CupertinoButton.filled(
                      onPressed: _refreshPreview,
                      child: const Text('Обновить превью'),
                    ),
                  ),
                ],
              ),

              if (canDelete) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: CupertinoButton(
                        color: CupertinoColors.destructiveRed,
                        onPressed: _delete,
                        child: const Text('Удалить заметку'),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),

              _PreviewCard(
                title: _preview?.displayTitle ?? '—',
                subtitle: _preview?.displaySubtitle ?? '—',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomPickerShell extends StatelessWidget {
  final String titleLeft;
  final String titleRight;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final Widget child;

  const _BottomPickerShell({
    required this.titleLeft,
    required this.titleRight,
    required this.onLeft,
    required this.onRight,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 280,
      color: CupertinoColors.systemBackground.resolveFrom(context),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  onPressed: onLeft,
                  child: Text(titleLeft),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  onPressed: onRight,
                  child: Text(titleRight),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final String title;
  final String subtitle;

  const _PreviewCard({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Превью', style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel)),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 15, color: CupertinoColors.secondaryLabel)),
        ],
      ),
    );
  }
}