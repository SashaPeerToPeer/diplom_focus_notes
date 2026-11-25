import 'package:flutter/cupertino.dart';

import 'app_settings.dart';
import 'fake_notes_settings_screen.dart';
import 'settings_ui.dart';

/// «Настройки» показа: фейковые заметки и список шаблонов и комбо.
///
/// - Нажатие на шаблон или комбо включает его для показа (шаблон —
///   зелёный, комбо — синий). Первые две заметки по порядку списка станут
///   закреплёнными.
/// - Порядок меняется перетаскиванием (за ручку справа или долгим нажатием).
/// - У каждого — «Копировать», «Изменить», «Удалить».
/// - «Выбрать» → отметить 2+ шаблона → «Объединить в комбо».
///
/// Всё сохраняется сразу, отдельной кнопки «Сохранить» у списка нет.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSettings appSettings = AppSettings();

  /// Режим «Выбрать» (для объединения в комбо).
  bool _selecting = false;

  /// Отмеченные в режиме «Выбрать» шаблоны.
  final Set<SettingsTemplate> _picked = {};

  List<TemplateEntry> get _entries => appSettings.entries;

  @override
  void initState() {
    super.initState();
    appSettings.loadSettings().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Изменить список и сразу сохранить.
  void _update(VoidCallback fn) {
    setState(fn);
    appSettings.saveTemplates();
  }

  // ── действия ──

  void _toggleShow(TemplateEntry e) => _update(() => e.selected = !e.selected);

  void _reorder(int from, int to) {
    if (to > from) to -= 1;
    _update(() => _entries.insert(to, _entries.removeAt(from)));
  }

  void _copy(int i) {
    final e = _entries[i];
    _update(() => _entries.insert(i + 1, switch (e) {
          SettingsTemplate t => t.copy(title: '${t.title} (копия)'),
          TemplateCombo c => c.copy(title: '${c.title} (копия)'),
        }));
  }

  Future<void> _edit(int i) async {
    final e = _entries[i];
    final changed = await Navigator.of(context).push<bool>(CupertinoPageRoute(
      builder: (_) => switch (e) {
        SettingsTemplate t => TemplateFormScreen(
            template: t,
            onSave: (updated) => _entries[_entries.indexOf(t)] = updated,
            onDelete: () => _entries.remove(t),
          ),
        TemplateCombo c => ComboFormScreen(appSettings: appSettings, combo: c),
      },
    ));
    if (changed == true && mounted) _update(() {});
  }

  Future<void> _add() async {
    final changed = await Navigator.of(context).push<bool>(CupertinoPageRoute(
      builder: (_) => TemplateFormScreen(onSave: (t) => _entries.add(t)),
    ));
    if (changed == true && mounted) _update(() {});
  }

  Future<void> _delete(int i) async {
    final e = _entries[i];
    switch (e) {
      case SettingsTemplate t:
        final ok = await confirmDelete(context, 'Удалить шаблон?', '«${t.title}» будет удалён.');
        if (ok && mounted) _update(() => _entries.remove(t));
      case TemplateCombo c:
        final action = await showCupertinoModalPopup<String>(
          context: context,
          builder: (ctx) => CupertinoActionSheet(
            title: Text('Комбо «${c.title}»'),
            message: const Text('Разобрать — шаблоны вернутся в список по отдельности. '
                'Удалить — комбо удалится вместе с шаблонами.'),
            actions: [
              CupertinoActionSheetAction(
                onPressed: () => Navigator.of(ctx).pop('split'),
                child: const Text('Разобрать на шаблоны'),
              ),
              CupertinoActionSheetAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.of(ctx).pop('delete'),
                child: const Text('Удалить вместе с шаблонами'),
              ),
            ],
            cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Отмена'),
            ),
          ),
        );
        if (!mounted) return;
        if (action == 'split') _update(() => splitCombo(appSettings, c));
        if (action == 'delete') _update(() => _entries.remove(c));
    }
  }

  void _startSelecting() => setState(() {
        _selecting = true;
        _picked.clear();
      });

  void _stopSelecting() => setState(() {
        _selecting = false;
        _picked.clear();
      });

  Future<void> _combine() async {
    // В порядке списка — это и порядок заметок в комбо.
    final templates = [for (final e in _entries) if (e is SettingsTemplate && _picked.contains(e)) e];
    final result = await askComboInfo(
      context,
      title: templates.map((t) => t.item).join(' + '),
      description: templates.map((t) => t.title).join(', '),
    );
    if (result == null || !mounted) return;
    _update(() {
      final at = _entries.indexOf(templates.first);
      final combo = TemplateCombo(
        title: result.title,
        description: result.description,
        templates: templates,
        selected: templates.any((t) => t.selected),
      );
      for (final t in templates) {
        t.selected = false;
      }
      _entries.removeWhere(templates.contains);
      _entries.insert(at, combo);
      _selecting = false;
      _picked.clear();
    });
  }

  // ── экран ──

  @override
  Widget build(BuildContext context) {
    final warnings = AppSettings.templateWarnings(appSettings.selectedTemplates);

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Настройки'),
        trailing: CupertinoButton(
          key: const ValueKey('select-mode'),
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          onPressed: _selecting ? _stopSelecting : (_entries.isEmpty ? null : _startSelecting),
          child: Text(_selecting ? 'Готово' : 'Выбрать',
              style: TextStyle(fontWeight: _selecting ? FontWeight.w600 : FontWeight.w400)),
        ),
      ),
      child: Stack(
        children: [
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FakeNotesCard(onTap: () async {
                          await Navigator.of(context).push(
                            CupertinoPageRoute(builder: (_) => FakeNotesSettingsScreen(appSettings)),
                          );
                          if (mounted) setState(() {});
                        }),
                        if (warnings.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _WarningBanner(warnings: warnings),
                        ],
                        const SizedBox(height: 22),
                        Padding(
                          padding: const EdgeInsets.only(left: 16, bottom: 6),
                          child: SectionHeader('Шаблоны и комбо · ${_entries.length}'),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverReorderableList(
                    itemCount: _entries.length,
                    onReorder: _reorder,
                    itemBuilder: (context, i) => _entryCard(i),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(32, 2, 32, 120),
                  sliver: SliverToBoxAdapter(
                    child: SectionFooter(
                      _entries.isEmpty
                          ? 'Шаблонов пока нет — добавьте кнопкой «+» внизу.'
                          : _selecting
                              ? 'Отметьте два или больше шаблона и нажмите «Объединить в комбо».'
                              : 'Нажмите на шаблон или комбо, чтобы включить его для показа: '
                                  'первые две заметки станут закреплёнными. Чтобы поменять порядок, '
                                  'перетащите за ручку справа или зажмите карточку.',
                    ),
                  ),
                ),
              ],
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _bottomBar()),
        ],
      ),
    );
  }

  Widget _entryCard(int i) {
    final e = _entries[i];
    final picked = e is SettingsTemplate && _picked.contains(e);
    final card = _EntryCard(
      entry: e,
      selecting: _selecting,
      picked: picked,
      onTap: () {
        if (!_selecting) return _toggleShow(e);
        if (e is SettingsTemplate) setState(() => picked ? _picked.remove(e) : _picked.add(e));
      },
      onCopy: () => _copy(i),
      onEdit: () => _edit(i),
      onDelete: () => _delete(i),
      handle: ReorderableDragStartListener(
        index: i,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(8, 10, 2, 10),
          child: Icon(CupertinoIcons.line_horizontal_3, color: CupertinoColors.systemGrey2, size: 22),
        ),
      ),
    );
    return ReorderableDelayedDragStartListener(
      key: ObjectKey(e),
      index: i,
      child: Padding(padding: const EdgeInsets.only(bottom: 10), child: card),
    );
  }

  Widget _bottomBar() {
    final canCombine = _picked.length >= 2;
    return Container(
      decoration: const BoxDecoration(
        color: CupertinoColors.systemGrey6,
        border: Border(top: BorderSide(color: CupertinoColors.separator, width: 0.3)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: _selecting
              ? Center(
                  child: CupertinoButton(
                    key: const ValueKey('combine-button'),
                    onPressed: canCombine ? _combine : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(CupertinoIcons.square_stack_3d_up, size: 22),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _picked.isEmpty ? 'Объединить в комбо' : 'Объединить в комбо (${_picked.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Row(
                  children: [
                    const Spacer(),
                    CupertinoButton(
                      key: const ValueKey('add-template'),
                      onPressed: _add,
                      child: const Icon(CupertinoIcons.add, size: 28),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Разобрать комбо: его шаблоны встают на его место по отдельности
/// (включены, если комбо было включено).
void splitCombo(AppSettings settings, TemplateCombo combo) {
  final at = settings.entries.indexOf(combo);
  if (at < 0) return;
  for (final t in combo.templates) {
    t.selected = combo.selected;
  }
  settings.entries
    ..removeAt(at)
    ..insertAll(at, combo.templates);
}

/// Подтверждение удаления; true — удалить.
Future<bool> confirmDelete(BuildContext context, String title, String text) async {
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Отмена')),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Удалить'),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Окно «Название и описание комбо» (null — «Отмена»).
Future<({String title, String description})?> askComboInfo(
  BuildContext context, {
  required String title,
  required String description,
}) async {
  final titleCtrl = TextEditingController(text: title);
  final descCtrl = TextEditingController(text: description);
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('Новое комбо'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoTextField(
              key: const ValueKey('combo-title-field'),
              controller: titleCtrl,
              placeholder: 'Название',
              autofocus: true,
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              key: const ValueKey('combo-desc-field'),
              controller: descCtrl,
              placeholder: 'Описание (необязательно)',
            ),
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Отмена')),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Объединить'),
        ),
      ],
    ),
  );
  final result = (title: titleCtrl.text.trim(), description: descCtrl.text.trim());
  titleCtrl.dispose();
  descCtrl.dispose();
  if (ok != true) return null;
  return (title: result.title.isEmpty ? 'Комбо' : result.title, description: result.description);
}

// ─────────────────────────────────────────────
// Карточки списка
// ─────────────────────────────────────────────

class _FakeNotesCard extends StatelessWidget {
  const _FakeNotesCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('fake-notes-card'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: CupertinoColors.systemYellow, borderRadius: BorderRadius.circular(8)),
              child: const Icon(CupertinoIcons.doc_text, color: CupertinoColors.white, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Фейковые заметки', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('Заметки вокруг шаблонов, для правдоподобия',
                      style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel)),
                ],
              ),
            ),
            const Icon(CupertinoIcons.chevron_forward, color: CupertinoColors.systemGrey2, size: 20),
          ],
        ),
      ),
    );
  }
}

class _WarningBanner extends StatelessWidget {
  const _WarningBanner({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('templates-warning'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: CupertinoColors.systemOrange.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1, right: 8),
            child: Icon(CupertinoIcons.exclamationmark_triangle_fill, color: CupertinoColors.systemOrange, size: 18),
          ),
          Expanded(
            child: Text(
              warnings.join('\n\n'),
              style: const TextStyle(fontSize: 13, height: 1.3, color: Color(0xFF8A4B00)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Карточка шаблона или комбо. Включённый для показа шаблон — зелёный,
/// комбо — синее.
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.selecting,
    required this.picked,
    required this.onTap,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
    required this.handle,
  });

  final TemplateEntry entry;
  final bool selecting;
  final bool picked;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Widget handle;

  @override
  Widget build(BuildContext context) {
    final isCombo = entry is TemplateCombo;
    final accent = isCombo ? CupertinoColors.systemBlue : CupertinoColors.systemGreen;
    final on = entry.selected;
    // В режиме «Выбрать» комбо не объединяются.
    final disabled = selecting && isCombo;

    final Widget leading;
    if (selecting) {
      leading = Icon(
        picked ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
        color: disabled
            ? CupertinoColors.systemGrey4
            : (picked ? CupertinoColors.activeBlue : CupertinoColors.systemGrey2),
        size: 26,
      );
    } else {
      leading = Icon(
        on ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
        color: on ? accent : CupertinoColors.systemGrey3,
        size: 26,
      );
    }

    Widget action(IconData icon, Color color, VoidCallback onPressed, String key) => CupertinoButton(
          key: ValueKey(key),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          minimumSize: Size.zero,
          onPressed: onPressed,
          child: Icon(icon, color: color, size: 20),
        );

    // Кнопки «Копировать», «Изменить», «Удалить» — в строке подписи
    // шаблона или внизу комбо, чтобы текст шёл на всю ширину.
    final actions = selecting
        ? const SizedBox.shrink()
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              action(CupertinoIcons.doc_on_doc, CupertinoColors.systemGrey, onCopy, 'copy-${entry.hashCode}'),
              action(CupertinoIcons.pencil, CupertinoColors.activeBlue, onEdit, 'edit-${entry.hashCode}'),
              action(CupertinoIcons.delete, CupertinoColors.destructiveRed, onDelete, 'delete-${entry.hashCode}'),
            ],
          );

    final body = switch (entry) {
      SettingsTemplate t => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.item.isEmpty ? 'Без предмета' : t.item,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text('${t.title} · ${_points(t.list.length)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel)),
                ),
                actions,
              ],
            ),
          ],
        ),
      TemplateCombo c => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${c.title}  ', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: CupertinoColors.systemBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text('КОМБО',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: CupertinoColors.systemBlue)),
                  ),
                ),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (c.description.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(c.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel)),
            ],
            const SizedBox(height: 6),
            for (var k = 0; k < c.templates.length; k++)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      margin: const EdgeInsets.only(right: 6, top: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: CupertinoColors.systemBlue.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Text('${k + 1}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: CupertinoColors.systemBlue)),
                    ),
                    Expanded(
                      child: Text(
                        '${c.templates[k].item} · ${c.templates[k].title}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, color: CupertinoColors.label),
                      ),
                    ),
                  ],
                ),
              ),
            if (!selecting) Align(alignment: Alignment.centerRight, child: actions),
          ],
        ),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : onTap,
      child: Opacity(
        opacity: disabled ? 0.45 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 8),
          decoration: BoxDecoration(
            color: on && !selecting ? accent.withValues(alpha: 0.12) : CupertinoColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on && !selecting ? accent.withValues(alpha: 0.55) : const Color(0x00000000),
              width: 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 1), child: leading),
              const SizedBox(width: 10),
              Expanded(child: body),
              handle,
            ],
          ),
        ),
      ),
    );
  }

  static String _points(int n) {
    final mod10 = n % 10, mod100 = n % 100;
    final word = mod10 == 1 && mod100 != 11
        ? 'пункт'
        : (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14) ? 'пункта' : 'пунктов');
    return '$n $word';
  }
}

// ─────────────────────────────────────────────
// Форма шаблона
// ─────────────────────────────────────────────

/// Форма шаблона: создание (без [template]) или редактирование.
/// [onSave] получает новый шаблон (выбор для показа сохраняется), потом
/// экран закрывается с `true`. [onDelete] — если шаблон можно удалить
/// отсюда (у шаблона внутри комбо — нельзя, его убирают из комбо).
class TemplateFormScreen extends StatefulWidget {
  const TemplateFormScreen({super.key, this.template, required this.onSave, this.onDelete});

  final SettingsTemplate? template;
  final ValueChanged<SettingsTemplate> onSave;
  final VoidCallback? onDelete;

  @override
  State<TemplateFormScreen> createState() => _TemplateFormScreenState();
}

class _TemplateFormScreenState extends State<TemplateFormScreen> {
  late final TextEditingController _item;
  late final TextEditingController _title;
  late final TextEditingController _list;

  bool get _isNew => widget.template == null;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    _item = TextEditingController(text: template?.item ?? '');
    _title = TextEditingController(text: template?.title ?? '');
    _list = TextEditingController(text: template?.list.join('\n') ?? '');
    _list.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _item.dispose();
    _title.dispose();
    _list.dispose();
    super.dispose();
  }

  int get _count => _list.text.split('\n').where((s) => s.trim().isNotEmpty).length;

  void _save() {
    widget.onSave(SettingsTemplate(
      _item.text,
      _title.text,
      _list.text.split('\n'),
      selected: widget.template?.selected ?? false,
    ));
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'Удалить шаблон?', '«${widget.template!.title}» будет удалён.');
    if (!ok || !mounted) return;
    widget.onDelete!();
    Navigator.of(context).pop(true);
  }

  Widget _section(String header, Widget child, {String? footer}) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.only(left: 16, bottom: 6), child: SectionHeader(header)),
            child,
            if (footer != null)
              Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: SectionFooter(footer)),
          ],
        ),
      );

  Widget _field(TextEditingController c, String placeholder, {int? maxLines = 1, Key? key}) => CupertinoTextField(
        key: key,
        controller: c,
        placeholder: placeholder,
        maxLines: maxLines,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: CupertinoNavigationBar(
        middle: Text(_isNew ? 'Новый шаблон' : 'Шаблон'),
        // Сохранить можно и сверху — не нужно листать длинный список вниз.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.onDelete != null && !_isNew) ...[
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                onPressed: _delete,
                child: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
              ),
              const SizedBox(width: 18),
            ],
            CupertinoButton(
              key: const ValueKey('template-save-top'),
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              onPressed: _save,
              child: const Text('Сохранить', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _section('Название заметки', _field(_title, 'Например, «100 актеров»', key: const ValueKey('template-title'))),
            _section(
              'Предмет',
              _field(_item, 'Например, «Леонардо Ди Каприо»', key: const ValueKey('template-item')),
              footer: 'Встанет в список под номером, который назовёт зритель.',
            ),
            _section(
              'Список · ${_EntryCard._points(_count)}',
              _field(_list, 'Каждый пункт с новой строки', maxLines: null, key: const ValueKey('template-list')),
            ),
            CupertinoButton.filled(onPressed: _save, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Экран комбо
// ─────────────────────────────────────────────

/// Комбо: название, описание и шаблоны внутри (порядок — порядок заметок).
/// Шаблоны можно изменить, убрать (вернутся в общий список), добавить из
/// общего списка, переставить. Ещё — копировать, разобрать, удалить.
/// Правки применяются по «Сохранить».
class ComboFormScreen extends StatefulWidget {
  const ComboFormScreen({super.key, required this.appSettings, required this.combo});

  final AppSettings appSettings;
  final TemplateCombo combo;

  @override
  State<ComboFormScreen> createState() => _ComboFormScreenState();
}

class _ComboFormScreenState extends State<ComboFormScreen> {
  late final TextEditingController _title = TextEditingController(text: widget.combo.title);
  late final TextEditingController _desc = TextEditingController(text: widget.combo.description);
  late final List<SettingsTemplate> _templates = List.of(widget.combo.templates);

  /// Шаблоны из общего списка, которые добавили в комбо (уйдут из списка).
  final List<SettingsTemplate> _added = [];

  /// Шаблоны, которые убрали из комбо (вернутся в общий список).
  final List<SettingsTemplate> _removed = [];

  bool get _dirty =>
      _title.text != widget.combo.title ||
      _desc.text != widget.combo.description ||
      _templates.length != widget.combo.templates.length ||
      [for (var i = 0; i < _templates.length; i++) !identical(_templates[i], widget.combo.templates[i])].any((x) => x);

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    _desc.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  List<TemplateEntry> get _entries => widget.appSettings.entries;

  /// Применить правки к комбо и списку.
  void _apply() {
    final combo = widget.combo;
    // Добавленные из общего списка уходят из него; убранные из комбо
    // возвращаются в общий список сразу после комбо.
    final removed = List.of(_removed);
    _entries.removeWhere((e) => _added.contains(e) && _templates.contains(e));
    combo
      ..title = _title.text.trim().isEmpty ? 'Комбо' : _title.text.trim()
      ..description = _desc.text.trim()
      ..templates = List.of(_templates);
    final at = _entries.indexOf(combo);
    for (final t in removed) {
      t.selected = false;
    }
    _entries.insertAll(at + 1, removed);
    _added.clear();
    _removed.clear();
  }

  void _save() {
    _apply();
    Navigator.of(context).pop(true);
  }

  Future<void> _editTemplate(int i) async {
    await Navigator.of(context).push<bool>(CupertinoPageRoute(
      builder: (_) => TemplateFormScreen(
        template: _templates[i],
        onSave: (updated) => setState(() {
          // Добавленный в этот раз шаблон ещё лежит в общем списке —
          // заменяем и там отметку, чтобы при сохранении он оттуда ушёл.
          final old = _templates[i];
          if (_added.remove(old)) {
            _entries[_entries.indexOf(old)] = updated;
            _added.add(updated);
          }
          _templates[i] = updated..selected = false;
        }),
      ),
    ));
  }

  Future<void> _addTemplate() async {
    final free = [for (final e in _entries) if (e is SettingsTemplate && !_templates.contains(e)) e];
    if (free.isEmpty) {
      await showMessage(context, 'Нет свободных шаблонов', 'Все шаблоны уже в комбо. Создайте новый на экране настроек.');
      return;
    }
    final chosen = await showCupertinoModalPopup<SettingsTemplate>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Добавить шаблон в комбо'),
        message: const Text('Шаблон перейдёт внутрь комбо.'),
        actions: [
          for (final t in free)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop(t),
              child: Text('${t.title} — ${t.item}'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Отмена'),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _templates.add(chosen);
      _added.add(chosen);
    });
  }

  void _removeAt(int i) {
    final t = _templates.removeAt(i);
    // Добавленный в этот раз — просто остаётся в общем списке.
    if (!_added.remove(t)) _removed.add(t);
  }

  void _copyCombo() {
    _apply();
    final at = _entries.indexOf(widget.combo);
    _entries.insert(at + 1, widget.combo.copy(title: '${widget.combo.title} (копия)'));
    Navigator.of(context).pop(true);
  }

  Future<void> _split() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Разобрать комбо?'),
        content: const Text('Шаблоны вернутся в список по отдельности, комбо исчезнет.'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Отмена')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Разобрать'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _apply();
    splitCombo(widget.appSettings, widget.combo);
    Navigator.of(context).pop(true);
  }

  Future<void> _deleteCombo() async {
    final ok = await confirmDelete(
      context,
      'Удалить комбо?',
      '«${widget.combo.title}» удалится вместе с шаблонами внутри. Чтобы сохранить шаблоны — разберите комбо.',
    );
    if (!ok || !mounted) return;
    _entries.remove(widget.combo);
    Navigator.of(context).pop(true);
  }

  Future<void> _onPopBlocked() async {
    final save = await askSaveChanges(context, text: 'Вы изменили комбо, но не сохранили его.');
    if (save == null || !mounted) return;
    if (save) {
      _save();
    } else {
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canRemove = _templates.length > 2;
    Widget field(TextEditingController c, String placeholder, Key key) => CupertinoTextField(
          key: key,
          controller: c,
          placeholder: placeholder,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
        );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemGroupedBackground,
        navigationBar: CupertinoNavigationBar(
          middle: const Text('Комбо'),
          trailing: CupertinoButton(
            key: const ValueKey('combo-save'),
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            onPressed: _save,
            child: const Text('Сохранить', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              const Padding(padding: EdgeInsets.only(left: 16, bottom: 6), child: SectionHeader('Название')),
              field(_title, 'Название', const ValueKey('combo-edit-title')),
              const SizedBox(height: 18),
              const Padding(padding: EdgeInsets.only(left: 16, bottom: 6), child: SectionHeader('Описание')),
              field(_desc, 'Описание (необязательно)', const ValueKey('combo-edit-desc')),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 6),
                child: SectionHeader('Шаблоны в комбо · ${_templates.length}'),
              ),
              Container(
                decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    ReorderableList(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _templates.length,
                      onReorder: (from, to) => setState(() {
                        if (to > from) to -= 1;
                        _templates.insert(to, _templates.removeAt(from));
                      }),
                      itemBuilder: (context, i) {
                        final t = _templates[i];
                        return Container(
                          key: ObjectKey(t),
                          color: CupertinoColors.white,
                          child: CupertinoListTile.notched(
                            leading: Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(color: CupertinoColors.systemBlue, shape: BoxShape.circle),
                              child: Text('${i + 1}',
                                  style: const TextStyle(color: CupertinoColors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                            ),
                            title: Text(t.item.isEmpty ? 'Без предмета' : t.item),
                            subtitle: Text('${t.title} · ${_EntryCard._points(t.list.length)}'),
                            onTap: () => _editTemplate(i),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CupertinoButton(
                                  key: ValueKey('combo-remove-$i'),
                                  padding: const EdgeInsets.all(6),
                                  minimumSize: Size.zero,
                                  onPressed: canRemove ? () => setState(() => _removeAt(i)) : null,
                                  child: Icon(CupertinoIcons.minus_circle_fill,
                                      color: canRemove ? CupertinoColors.destructiveRed : CupertinoColors.systemGrey4,
                                      size: 22),
                                ),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: const Padding(
                                    padding: EdgeInsets.fromLTRB(6, 8, 0, 8),
                                    child: Icon(CupertinoIcons.line_horizontal_3, color: CupertinoColors.systemGrey2),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    CupertinoListTile.notched(
                      key: const ValueKey('combo-add-template'),
                      leading: const Icon(CupertinoIcons.add_circled_solid, color: CupertinoColors.activeBlue, size: 26),
                      title: const Text('Добавить шаблон', style: TextStyle(color: CupertinoColors.activeBlue)),
                      onTap: _addTemplate,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                child: SectionFooter(
                  'Порядок шаблонов — порядок заметок в показе. Нажмите на шаблон, чтобы изменить его. '
                  '${canRemove ? 'Убранный шаблон вернётся в общий список.' : 'В комбо минимум два шаблона — чтобы оставить один, разберите комбо.'}',
                ),
              ),
              Container(
                decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    CupertinoListTile.notched(
                      key: const ValueKey('combo-copy'),
                      leading: const Icon(CupertinoIcons.doc_on_doc, color: CupertinoColors.activeBlue),
                      title: const Text('Копировать комбо'),
                      onTap: _copyCombo,
                    ),
                    CupertinoListTile.notched(
                      key: const ValueKey('combo-split'),
                      leading: const Icon(CupertinoIcons.square_split_2x1, color: CupertinoColors.activeBlue),
                      title: const Text('Разобрать на шаблоны'),
                      onTap: _split,
                    ),
                    CupertinoListTile.notched(
                      key: const ValueKey('combo-delete'),
                      leading: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
                      title: const Text('Удалить комбо', style: TextStyle(color: CupertinoColors.destructiveRed)),
                      onTap: _deleteCombo,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
