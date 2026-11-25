import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_screen.dart' show HomeMetrics, HomeWeatherWidget;
import 'image_pick.dart';
import 'settings_ui.dart';
import 'trick_logic.dart';

/// «Иконки на экранах»: все места главного экрана по вкладкам
/// (Экран 1 / 2 / 3 / Док) с уменьшенной копией экрана и списком.
///
/// На каждое место можно поставить любую стандартную иконку («Выбрать из
/// стандартных» или перетащить на превью), а иконке — свою картинку и
/// подпись. Цифра для фокуса привязана к месту: иконка, поставленная на
/// место «Годинника», даёт его цифру.
///
/// Как и в «Доп. настройки», изменения применяются только по «Сохранить».
/// Если иконка стоит на экранах 1–3 дважды (док не в счёт), сохранить
/// нельзя.
class IconsEditorScreen extends StatefulWidget {
  const IconsEditorScreen({super.key, this.pickImage = pickImageFromGallery});

  /// Выбор картинки; в тестах подменяется.
  final ImagePickFn pickImage;

  @override
  State<IconsEditorScreen> createState() => _IconsEditorScreenState();
}

/// Цифра, которую даёт ячейка [cell] на вкладке [tab] (null — не цифра).
int? _digitFor(int tab, int cell) {
  if (tab == 0) return digitForIconIndex(cell);
  if (tab == 1) return cell == 9 ? 0 : digitForIconIndex(cell);
  return null;
}

/// Ячейка места номер [i] на вкладке [tab] (для дока — колонка).
int _cellFor(int tab, int i) => tab == 0 ? kPage1FirstCell + i : i;

/// Где стоит каждая иконка: id иконки → названия экранов (с доком).
Map<String, List<String>> _whereIcons(AppearanceData look) {
  final where = <String, List<String>>{};
  for (var g = 0; g < kAllIconGroups.length; g++) {
    for (final slot in kAllIconGroups[g]) {
      where.putIfAbsent(look.placed(slot).id, () => []).add(kIconGroupNames[g]);
    }
  }
  return where;
}

/// «Экран 1, Экран 2» или «Экран 1 ×2».
String _joinPlaces(List<String> names) {
  final counts = <String, int>{};
  for (final n in names) {
    counts[n] = (counts[n] ?? 0) + 1;
  }
  return [for (final e in counts.entries) e.value > 1 ? '${e.key} ×${e.value}' : e.key].join(', ');
}

class _IconsEditorScreenState extends State<IconsEditorScreen> {
  final AppearanceStore _store = AppearanceStore.instance;

  int _tab = 0;
  bool _showDigits = false;
  late Map<String, Uint8List> _images = Map.of(_store.value.iconImages);
  late Map<String, String> _labels = Map.of(_store.value.iconLabels);
  late Map<String, String> _slots = Map.of(_store.value.slots);
  bool _justSaved = false;

  bool get _dirty =>
      !mapEquals(_images, _store.value.iconImages) ||
      !mapEquals(_labels, _store.value.iconLabels) ||
      !mapEquals(_slots, _store.value.slots);

  AppearanceData get _draft =>
      _store.value.copyWith(iconImages: _images, iconLabels: _labels, slots: _slots);

  List<HomeIcon> get _slotsOfTab => kAllIconGroups[_tab];

  void _change(VoidCallback fn) => setState(() {
        _justSaved = false;
        fn();
      });

  /// Поставить иконку [iconId] на место [slotId]. Стандартная расстановка
  /// не хранится.
  void _place(String slotId, String iconId) {
    if (slotId == iconId) {
      _slots.remove(slotId);
    } else {
      _slots[slotId] = iconId;
    }
  }

  /// Поменять местами иконки двух мест (перетаскивание на превью).
  void _swap(String fromSlot, String toSlot) {
    final draft = _draft;
    final fromIcon = draft.placed(kIconById[fromSlot]!).id;
    final toIcon = draft.placed(kIconById[toSlot]!).id;
    _change(() {
      _place(fromSlot, toIcon);
      _place(toSlot, fromIcon);
    });
  }

  // ── действия с местом ──

  Future<void> _openSlot(HomeIcon slot) async {
    final draft = _draft;
    final icon = draft.placed(slot);
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(draft.iconLabel(icon)),
        message: Text(
          icon.id == slot.id ? 'Стандартная: «${icon.label}»' : 'Стандартная на этом месте: «${slot.label}»',
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('standard'),
            child: const Text('Выбрать из стандартных'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('image'),
            child: const Text('Выбрать картинку'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('label'),
            child: const Text('Изменить подпись'),
          ),
          if (draft.isSlotChanged(slot))
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('reset'),
              child: const Text('Сбросить к стандартной'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Отмена'),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'standard':
        await _chooseStandard(slot);
      case 'image':
        await _pickImage(icon);
      case 'label':
        await _rename(icon);
      case 'reset':
        // На место возвращается стандартная иконка в стандартном виде.
        _change(() {
          _slots.remove(slot.id);
          _images.remove(slot.id);
          _labels.remove(slot.id);
        });
    }
  }

  Future<void> _chooseStandard(HomeIcon slot) async {
    final draft = _draft;
    final chosen = await showCupertinoModalPopup<HomeIcon>(
      context: context,
      builder: (_) => _StandardPicker(look: draft, current: draft.placed(slot)),
    );
    if (chosen == null || !mounted) return;
    _change(() => _place(slot.id, chosen.id));
  }

  Future<void> _pickImage(HomeIcon icon) async {
    Uint8List? bytes;
    try {
      bytes = await widget.pickImage(PickPurpose.icon);
    } catch (e) {
      if (mounted) await showMessage(context, 'Не удалось открыть фото', '$e');
      return;
    }
    if (bytes == null || !mounted) return;
    _change(() => _images[icon.id] = bytes!);
  }

  Future<void> _rename(HomeIcon icon) async {
    final controller = TextEditingController(text: _draft.iconLabel(icon));
    final result = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Подпись иконки'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            key: const ValueKey('icon-label-field'),
            controller: controller,
            autofocus: true,
            placeholder: icon.label,
            clearButtonMode: OverlayVisibilityMode.editing,
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Отмена')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final text = result.trim();
    // Пусто или как стандартная — значит, своей подписи нет.
    _change(() {
      if (text.isEmpty || text == icon.label) {
        _labels.remove(icon.id);
      } else {
        _labels[icon.id] = text;
      }
    });
  }

  Future<void> _resetAll() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Сбросить все иконки?'),
        content: const Text('Расстановка, картинки и подписи вернутся к стандартным (после «Сохранить»).'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Отмена')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Сбросить'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _change(() {
        _images = {};
        _labels = {};
        _slots = {};
      });
    }
  }

  // ── сохранение ──

  /// false — не сохранено (есть повторы).
  Future<bool> _save() async {
    final dups = _draft.duplicates();
    if (dups.isNotEmpty) {
      await showMessage(
        context,
        'Нельзя сохранить',
        'Иконка может стоять на экранах только один раз (док не в счёт). Повторяются:\n'
            '${dups.entries.map((e) => '«${_draft.iconLabel(e.key)}» — ${_joinPlaces(e.value)}').join('\n')}',
      );
      return false;
    }
    await _store.save(_draft);
    if (mounted) setState(() => _justSaved = true);
    return true;
  }

  Future<void> _onPopBlocked() async {
    final save = await askSaveChanges(context);
    if (save == null || !mounted) return;
    if (save) {
      if (!await _save()) return;
    } else {
      setState(() {
        _images = Map.of(_store.value.iconImages);
        _labels = Map.of(_store.value.iconLabels);
        _slots = Map.of(_store.value.slots);
      });
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ── экран ──

  String _subtitle(HomeIcon slot, int cell, AppearanceData draft, Map<HomeIcon, List<String>> dups) {
    final icon = draft.placed(slot);
    final parts = <String>[];
    // Цифра — первой: самое важное для фокусника и не должна обрезаться.
    final digit = _digitFor(_tab, cell);
    if (digit != null) parts.add('цифра $digit');
    if (dups.containsKey(icon)) parts.add('повтор');
    if (icon.id != slot.id) parts.add('вместо «${slot.label}»');
    if (draft.isIconImageChanged(icon)) parts.add('своя картинка');
    // Стандартное название видно в меню иконки.
    if (draft.isIconLabelChanged(icon)) parts.add('своя подпись');
    if (!draft.isSlotChanged(slot)) parts.add('стандартная');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final dups = draft.duplicates();
    final anyChanged = _images.isNotEmpty || _labels.isNotEmpty || _slots.isNotEmpty;
    final hasDigits = _tab <= 1;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemGroupedBackground,
        navigationBar: CupertinoNavigationBar(
          middle: const Text('Иконки на экранах'),
          trailing: SaveNavButton(dirty: _dirty, justSaved: _justSaved, onSave: _save),
        ),
        child: SafeArea(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: CupertinoSlidingSegmentedControl<int>(
                  groupValue: _tab,
                  children: {for (var i = 0; i < kIconGroupNames.length; i++) i: Text(kIconGroupNames[i])},
                  onValueChanged: (v) => setState(() => _tab = v ?? _tab),
                ),
              ),
              if (dups.isNotEmpty) _DuplicatesWarning(dups: dups, look: draft),
              CupertinoListSection.insetGrouped(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                children: [
                  CupertinoListTile(
                    title: Text(
                      'Показать цифры',
                      style: TextStyle(color: hasDigits ? null : CupertinoColors.inactiveGray),
                    ),
                    trailing: CupertinoSwitch(
                      key: const ValueKey('digits-switch'),
                      value: _showDigits,
                      onChanged: (v) => setState(() => _showDigits = v),
                    ),
                  ),
                ],
              ),
              Center(
                child: _EditorPreview(
                  tab: _tab,
                  look: draft,
                  showDigits: _showDigits,
                  duplicates: dups.keys.toSet(),
                  onTapSlot: _openSlot,
                  onSwap: _swap,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 10, 32, 0),
                child: Text(
                  _showDigits && !hasDigits
                      ? 'На этом экране цифр нет — они на экранах 1 и 2.'
                      : 'Нажмите на иконку, чтобы заменить её или поменять картинку и подпись. '
                          'Зажмите и перетащите на другую — они поменяются местами.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel),
                ),
              ),
              CupertinoListSection.insetGrouped(
                header: SectionHeader('${kIconGroupNames[_tab]} · ${_slotsOfTab.length}'),
                children: [
                  for (var i = 0; i < _slotsOfTab.length; i++)
                    _slotTile(_slotsOfTab[i], _cellFor(_tab, i), draft, dups),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                child: CupertinoButton(
                  color: CupertinoColors.white,
                  onPressed: anyChanged ? _resetAll : null,
                  child: Text(
                    'Сбросить все иконки',
                    style: TextStyle(
                      color: anyChanged ? CupertinoColors.destructiveRed : CupertinoColors.inactiveGray,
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

  Widget _slotTile(HomeIcon slot, int cell, AppearanceData draft, Map<HomeIcon, List<String>> dups) {
    final icon = draft.placed(slot);
    final duplicate = _tab != 3 && dups.containsKey(icon);
    return CupertinoListTile.notched(
      key: ValueKey('icon-tile-${slot.id}'),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image(image: draft.iconImage(icon), width: 28, height: 28, fit: BoxFit.cover),
      ),
      leadingSize: 28,
      title: Text(draft.iconLabel(icon)),
      subtitle: Text(
        _subtitle(slot, cell, draft, dups),
        style: duplicate ? const TextStyle(color: CupertinoColors.destructiveRed) : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (draft.isSlotChanged(slot)) _ChangedDot(color: duplicate ? CupertinoColors.destructiveRed : null),
          const CupertinoListTileChevron(),
        ],
      ),
      onTap: () => _openSlot(slot),
    );
  }
}

class _ChangedDot extends StatelessWidget {
  const _ChangedDot({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(color: color ?? CupertinoColors.activeBlue, shape: BoxShape.circle),
    );
  }
}

/// Красная плашка над превью: какие иконки повторяются и где.
class _DuplicatesWarning extends StatelessWidget {
  const _DuplicatesWarning({required this.dups, required this.look});

  final Map<HomeIcon, List<String>> dups;
  final AppearanceData look;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('duplicates-warning'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x1AFF3B30),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1, right: 8),
            child: Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 18, color: CupertinoColors.destructiveRed),
          ),
          Expanded(
            child: Text(
              'Повторяются: '
              '${dups.entries.map((e) => '«${look.iconLabel(e.key)}» (${_joinPlaces(e.value)})').join(', ')}. '
              'Так сохранить нельзя.',
              style: const TextStyle(fontSize: 13, height: 1.3, color: CupertinoColors.destructiveRed),
            ),
          ),
        ],
      ),
    );
  }
}

/// Уменьшенная копия главного экрана с черновой расстановкой, картинками
/// и подписями. Раскладка та же, что на главном экране (HomeMetrics),
/// просто вписана в рамку телефона.
///
/// Иконки активной вкладки можно нажать (меню места) и перетащить на
/// другую иконку той же вкладки — они поменяются местами.
class _EditorPreview extends StatelessWidget {
  const _EditorPreview({
    required this.tab,
    required this.look,
    required this.showDigits,
    required this.duplicates,
    required this.onTapSlot,
    required this.onSwap,
  });

  final int tab;
  final AppearanceData look;
  final bool showDigits;
  final Set<HomeIcon> duplicates;
  final ValueChanged<HomeIcon> onTapSlot;
  final void Function(String fromSlot, String toSlot) onSwap;

  static const double _height = 360;
  static const double _frame = 5;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final m = HomeMetrics(screen, MediaQuery.paddingOf(context));
    final width = _height * screen.width / screen.height;
    // Во сколько раз превью меньше экрана (FittedBox.cover по высоте).
    final scale = (_height - 2 * _frame) / screen.height;
    final isDock = tab == 3;
    final pageTab = isDock ? 0 : tab;
    final pageSlots = kAllIconGroups[pageTab];

    Widget label(String text) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: m.labelSize, height: 1.25, letterSpacing: 0, color: const Color(0xFFFFFFFF)),
        );

    /// Картинка иконки с отметками: изменена, повтор, цифра, наведение.
    Widget face(HomeIcon slot, {required bool active, int? digit, bool hovered = false}) {
      final icon = look.placed(slot);
      final s = m.iconSize;
      final duplicate = active && !isDock && duplicates.contains(icon);
      Widget ring(Color color) => Positioned(
            left: -s * 0.07,
            top: -s * 0.07,
            right: -s * 0.07,
            bottom: -s * 0.07,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(m.iconRadius + s * 0.07),
                border: Border.all(color: color, width: s * 0.06),
              ),
            ),
          );

      return Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(m.iconRadius),
            child: Image(image: look.iconImage(icon), width: s, height: s, fit: BoxFit.cover),
          ),
          if (digit != null) ...[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x52000000),
                  borderRadius: BorderRadius.circular(m.iconRadius),
                ),
              ),
            ),
            Positioned.fill(
              child: Center(
                child: Container(
                  key: ValueKey('digit-badge-${slot.id}'),
                  width: s * 0.58,
                  height: s * 0.58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xF2FFFFFF),
                    borderRadius: BorderRadius.circular(s * 0.17),
                    boxShadow: [BoxShadow(color: const Color(0x40000000), blurRadius: s * 0.12, offset: Offset(0, s * 0.03))],
                  ),
                  child: Text(
                    '$digit',
                    style: TextStyle(
                      fontSize: s * 0.4,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1C1C1E),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (duplicate) ring(CupertinoColors.destructiveRed),
          if (hovered) ring(const Color(0xFFFFFFFF)),
          if (look.isSlotChanged(slot))
            Positioned(
              right: -s * 0.08,
              top: -s * 0.08,
              child: Container(
                width: s * 0.3,
                height: s * 0.3,
                decoration: BoxDecoration(
                  color: duplicate ? CupertinoColors.destructiveRed : CupertinoColors.activeBlue,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFFFFF), width: s * 0.04),
                ),
              ),
            ),
        ],
      );
    }

    /// Место с иконкой (и подписью, если [withLabel]).
    Widget slotView(HomeIcon slot, int cell, {required bool active, required bool withLabel}) {
      final digit = showDigits && active ? _digitFor(tab, cell) : null;
      // Когда цифры показаны, остальные иконки приглушены — блок виден сразу.
      final dimmed = showDigits && active && tab <= 1 && digit == null;

      Widget body({bool hovered = false}) {
        final content = withLabel
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  face(slot, active: active, digit: digit, hovered: hovered),
                  SizedBox(height: m.labelGap),
                  label(look.iconLabel(look.placed(slot))),
                ],
              )
            : face(slot, active: active, digit: digit, hovered: hovered);
        return Opacity(opacity: dimmed ? 0.45 : 1, child: content);
      }

      if (!active) return body();

      final feedbackSize = m.iconSize * scale * 1.15;
      return DragTarget<String>(
        onWillAcceptWithDetails: (d) => d.data != slot.id,
        onAcceptWithDetails: (d) => onSwap(d.data, slot.id),
        builder: (context, candidates, _) => LongPressDraggable<String>(
          data: slot.id,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: Container(
              width: feedbackSize,
              height: feedbackSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(m.iconRadius * scale * 1.15),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(m.iconRadius * scale * 1.15),
                child: Image(image: look.iconImage(look.placed(slot)), fit: BoxFit.cover),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.25, child: body()),
          child: GestureDetector(
            key: ValueKey('preview-slot-${slot.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTapSlot(slot),
            child: body(hovered: candidates.isNotEmpty),
          ),
        ),
      );
    }

    final page = Opacity(
      opacity: isDock ? 0.35 : 1,
      child: Stack(
        children: [
          if (pageTab == 0)
            for (final (col, title) in [(0, 'Погода'), (2, 'Фото')])
              Positioned(
                left: m.widgetCenterX(col) - m.widgetSize / 2,
                top: m.rowTop(0),
                width: m.widgetSize,
                child: Opacity(
                  opacity: showDigits && !isDock ? 0.45 : 1,
                  child: Column(
                    children: [
                      SizedBox.square(
                        dimension: m.widgetSize,
                        child: col == 0
                            ? HomeWeatherWidget(m: m)
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(m.widgetRadius),
                                child: Image(image: look.photoWidgetImage, fit: BoxFit.cover),
                              ),
                      ),
                      SizedBox(height: m.labelGap),
                      label(title),
                    ],
                  ),
                ),
              ),
          for (var i = 0; i < pageSlots.length; i++)
            Positioned(
              left: m.columnCenter(_cellFor(pageTab, i) % 4) - m.labelWidth / 2,
              top: m.rowTop(_cellFor(pageTab, i) ~/ 4),
              width: m.labelWidth,
              child: slotView(pageSlots[i], _cellFor(pageTab, i), active: !isDock, withLabel: true),
            ),
        ],
      ),
    );

    final dock = Stack(
      children: [
        Positioned(
          left: m.dockSide,
          right: m.dockSide,
          bottom: m.dockBottom,
          height: m.dockHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x66A0A0A0),
              borderRadius: BorderRadius.circular(m.dockRadius),
              border: isDock ? Border.all(color: CupertinoColors.activeBlue, width: 4) : null,
            ),
          ),
        ),
        for (var col = 0; col < kDockIcons.length; col++)
          Positioned(
            left: m.columnCenter(col) - m.iconSize / 2,
            bottom: m.dockBottom + (m.dockHeight - m.iconSize) / 2,
            child: Opacity(
              opacity: showDigits && !isDock ? 0.45 : 1,
              child: slotView(kDockIcons[col], col, active: isDock, withLabel: false),
            ),
          ),
      ],
    );

    return Container(
      width: width,
      height: _height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF1C1C1E), width: _frame),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: screen.width,
            height: screen.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(image: look.wallpaperImage, fit: BoxFit.cover),
                Positioned.fill(child: page),
                Positioned.fill(child: dock),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «Выбрать из стандартных»: все стандартные иконки по экранам; под
/// каждой — где она стоит сейчас. Возвращает выбранную иконку.
class _StandardPicker extends StatelessWidget {
  const _StandardPicker({required this.look, required this.current});

  final AppearanceData look;

  /// Иконка, которая стоит на месте сейчас (отмечена).
  final HomeIcon current;

  @override
  Widget build(BuildContext context) {
    final where = _whereIcons(look);
    final textStyle = CupertinoTheme.of(context).textTheme.textStyle;

    return DefaultTextStyle(
      style: textStyle,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.78,
        decoration: const BoxDecoration(
          color: CupertinoColors.systemGroupedBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              SizedBox(
                height: 52,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Text('Стандартные иконки', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    Positioned(
                      left: 4,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Отмена'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (var g = 0; g < kAllIconGroups.length; g++) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                        child: SectionHeader(kIconGroupNames[g]),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(
                          children: [
                            for (final icon in kAllIconGroups[g])
                              _PickerItem(
                                icon: icon,
                                look: look,
                                selected: icon.id == current.id,
                                where: where[icon.id],
                              ),
                          ],
                        ),
                      ),
                    ],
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

class _PickerItem extends StatelessWidget {
  const _PickerItem({required this.icon, required this.look, required this.selected, required this.where});

  final HomeIcon icon;
  final AppearanceData look;
  final bool selected;

  /// Где стоит сейчас (null — нигде).
  final List<String>? where;

  @override
  Widget build(BuildContext context) {
    final itemWidth = (MediaQuery.sizeOf(context).width - 24) / 4;
    return GestureDetector(
      key: ValueKey('std-icon-${icon.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(icon),
      child: SizedBox(
        width: itemWidth,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: selected ? CupertinoColors.activeBlue : const Color(0x00000000),
                    width: 2.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image(image: look.iconImage(icon), width: 50, height: 50, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                look.iconLabel(icon),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                selected ? 'здесь' : (where == null ? 'не стоит' : _joinPlaces(where!)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: selected ? CupertinoColors.activeBlue : CupertinoColors.secondaryLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
