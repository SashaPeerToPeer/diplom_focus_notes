import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_screen.dart' show HomeMetrics, HomeWeatherWidget;
import 'image_pick.dart';
import 'settings_ui.dart';
import 'trick_logic.dart';

/// «Иконки на экранах»: все иконки главного экрана по вкладкам
/// (Экран 1 / 2 / 3 / Док) с уменьшенной копией экрана и списком.
/// Для каждой иконки — своя картинка, своя подпись, сброс к стандартной.
///
/// Как и в «Доп. настройки», изменения применяются только по «Сохранить».
/// Расположение иконок не меняется — блок цифр остаётся на месте.
class IconsEditorScreen extends StatefulWidget {
  const IconsEditorScreen({super.key, this.pickImage = pickImageFromGallery});

  /// Выбор картинки; в тестах подменяется.
  final ImagePickFn pickImage;

  @override
  State<IconsEditorScreen> createState() => _IconsEditorScreenState();
}

const List<String> _tabNames = ['Экран 1', 'Экран 2', 'Экран 3', 'Док'];

class _IconsEditorScreenState extends State<IconsEditorScreen> {
  final AppearanceStore _store = AppearanceStore.instance;

  int _tab = 0;
  late Map<String, Uint8List> _images = Map.of(_store.value.iconImages);
  late Map<String, String> _labels = Map.of(_store.value.iconLabels);
  bool _justSaved = false;

  bool get _dirty =>
      !mapEquals(_images, _store.value.iconImages) || !mapEquals(_labels, _store.value.iconLabels);

  AppearanceData get _draft => _store.value.copyWith(iconImages: _images, iconLabels: _labels);

  List<HomeIcon> get _icons => kAllIconGroups[_tab];

  int get _firstCell => _tab == 0 ? kPage1FirstCell : 0;

  void _change(VoidCallback fn) => setState(() {
        _justSaved = false;
        fn();
      });

  // ── действия с иконкой ──

  Future<void> _openIcon(HomeIcon icon) async {
    final draft = _draft;
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(draft.iconLabel(icon)),
        message: Text('Стандартная: «${icon.label}»'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('image'),
            child: const Text('Выбрать картинку'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('label'),
            child: const Text('Изменить подпись'),
          ),
          if (draft.isIconChanged(icon))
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
      case 'image':
        await _pickImage(icon);
      case 'label':
        await _rename(icon);
      case 'reset':
        _change(() {
          _images.remove(icon.id);
          _labels.remove(icon.id);
        });
    }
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
        content: const Text('Все картинки и подписи вернутся к стандартным (после «Сохранить»).'),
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
      });
    }
  }

  // ── сохранение ──

  Future<void> _save() async {
    await _store.save(_draft);
    if (!mounted) return;
    setState(() => _justSaved = true);
  }

  Future<void> _onPopBlocked() async {
    final save = await askSaveChanges(context);
    if (save == null || !mounted) return;
    if (save) {
      await _save();
    } else {
      setState(() {
        _images = Map.of(_store.value.iconImages);
        _labels = Map.of(_store.value.iconLabels);
      });
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ── экран ──

  String _subtitle(HomeIcon icon, int cell) {
    final draft = _draft;
    final parts = <String>[];
    // Цифра — первой: самое важное для фокусника и не должна обрезаться.
    if (_tab <= 1) {
      final digit = _tab == 1 && cell == 9 ? 0 : digitForIconIndex(cell);
      if (digit != null) parts.add('цифра $digit');
    }
    if (draft.isIconImageChanged(icon)) parts.add('своя картинка');
    // Стандартное название видно в меню иконки.
    if (draft.isIconLabelChanged(icon)) parts.add('своя подпись');
    if (!draft.isIconChanged(icon)) parts.add('стандартная');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final anyChanged = _images.isNotEmpty || _labels.isNotEmpty;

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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: CupertinoSlidingSegmentedControl<int>(
                  groupValue: _tab,
                  children: {for (var i = 0; i < _tabNames.length; i++) i: Text(_tabNames[i])},
                  onValueChanged: (v) => setState(() => _tab = v ?? _tab),
                ),
              ),
              Center(child: _EditorPreview(tab: _tab, look: draft, onTapIcon: _openIcon)),
              const Padding(
                padding: EdgeInsets.fromLTRB(32, 10, 32, 0),
                child: Text(
                  'Нажмите на иконку — на экране выше или в списке, — чтобы заменить картинку или подпись.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel),
                ),
              ),
              CupertinoListSection.insetGrouped(
                header: SectionHeader('${_tabNames[_tab]} · ${_icons.length}'),
                children: [
                  for (var i = 0; i < _icons.length; i++)
                    _iconTile(_icons[i], _tab == 3 ? i : _firstCell + i, draft),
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

  Widget _iconTile(HomeIcon icon, int cell, AppearanceData draft) {
    final changed = draft.isIconChanged(icon);
    return CupertinoListTile.notched(
      key: ValueKey('icon-tile-${icon.id}'),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image(image: draft.iconImage(icon), width: 28, height: 28, fit: BoxFit.cover),
      ),
      leadingSize: 28,
      title: Text(draft.iconLabel(icon)),
      subtitle: Text(_subtitle(icon, cell)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (changed) const _ChangedDot(),
          const CupertinoListTileChevron(),
        ],
      ),
      onTap: () => _openIcon(icon),
    );
  }
}

class _ChangedDot extends StatelessWidget {
  const _ChangedDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.only(right: 8),
      decoration: const BoxDecoration(color: CupertinoColors.activeBlue, shape: BoxShape.circle),
    );
  }
}

/// Уменьшенная копия главного экрана с черновыми картинками и подписями.
/// Раскладка та же, что на главном экране (HomeMetrics), просто вписана
/// в рамку телефона.
class _EditorPreview extends StatelessWidget {
  const _EditorPreview({required this.tab, required this.look, required this.onTapIcon});

  final int tab;
  final AppearanceData look;
  final ValueChanged<HomeIcon> onTapIcon;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final m = HomeMetrics(screen, MediaQuery.paddingOf(context));
    const height = 360.0;
    final width = height * screen.width / screen.height;
    final isDock = tab == 3;
    final pageIcons = kAllIconGroups[isDock ? 0 : tab];
    final firstCell = (isDock || tab == 0) ? kPage1FirstCell : 0;

    Widget label(String text) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: m.labelSize, height: 1.25, letterSpacing: 0, color: const Color(0xFFFFFFFF)),
        );

    Widget icon(HomeIcon i, {required bool tappable}) {
      final img = Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(m.iconRadius),
            child: Image(image: look.iconImage(i), width: m.iconSize, height: m.iconSize, fit: BoxFit.cover),
          ),
          if (look.isIconChanged(i))
            Positioned(
              right: -m.iconSize * 0.08,
              top: -m.iconSize * 0.08,
              child: Container(
                width: m.iconSize * 0.3,
                height: m.iconSize * 0.3,
                decoration: BoxDecoration(
                  color: CupertinoColors.activeBlue,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFFFFF), width: m.iconSize * 0.04),
                ),
              ),
            ),
        ],
      );
      return tappable ? GestureDetector(onTap: () => onTapIcon(i), child: img) : img;
    }

    final page = Opacity(
      opacity: isDock ? 0.35 : 1,
      child: Stack(
        children: [
          if (tab == 0 || isDock) ...[
            for (final (col, title) in [(0, 'Погода'), (2, 'Фото')])
              Positioned(
                left: m.widgetCenterX(col) - m.widgetSize / 2,
                top: m.rowTop(0),
                width: m.widgetSize,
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
          ],
          for (var i = 0; i < pageIcons.length; i++)
            Positioned(
              left: m.columnCenter((firstCell + i) % 4) - m.labelWidth / 2,
              top: m.rowTop((firstCell + i) ~/ 4),
              width: m.labelWidth,
              child: Column(
                children: [
                  icon(pageIcons[i], tappable: !isDock),
                  SizedBox(height: m.labelGap),
                  label(look.iconLabel(pageIcons[i])),
                ],
              ),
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
            child: icon(kDockIcons[col], tappable: isDock),
          ),
      ],
    );

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF1C1C1E), width: 5),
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
