import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/services.dart' show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;

import 'appearance.dart';
import 'home_defaults.dart';
import 'home_folder.dart';
import 'home_screen.dart' show HomeBadge, HomeMetrics, HomeWeatherWidget;
import 'image_pick.dart';
import 'settings_ui.dart';
import 'trick_logic.dart';

/// «Иконки на экранах»: все места главного экрана по вкладкам
/// (Экран 1 / 2 / 3 / Док) с уменьшенной копией экрана и списком.
///
/// На каждое место можно поставить любую готовую иконку — стандартную
/// или мою («Выбрать из готовых» или перетащить на превью). Иконка — это
/// картинка: новая картинка у стандартной иконки делает новую, «мою»
/// иконку на этом месте, а стандартная не меняется и попадает в
/// «Свободные иконки». Подпись можно поменять у любой иконки — иконка
/// остаётся той же. Цифра для фокуса привязана к месту: иконка на месте
/// «Годинника» даёт его цифру.
///
/// Третий экран — без цифр: на него можно добавлять иконки и убирать их.
/// «Нотатки» стоят только там (их можно переставить в любую ячейку, но
/// нельзя заменить, убрать или поставить на другой экран) — только они
/// открывают заметки. У них можно поменять подпись, но не картинку.
///
/// Как и в «Доп. настройки», изменения применяются только по «Сохранить».
/// Если одна картинка стоит на экранах 1–3 дважды (док не в счёт),
/// сохранить нельзя.
class IconsEditorScreen extends StatefulWidget {
  const IconsEditorScreen({super.key, this.pickImage = pickImageFromGallery});

  /// Выбор картинки; в тестах подменяется.
  final ImagePickFn pickImage;

  @override
  State<IconsEditorScreen> createState() => _IconsEditorScreenState();
}

const int _page3Tab = 2;
const int _dockTab = 3;

/// Цифра, которую даёт ячейка [cell] на вкладке [tab] (null — не цифра).
int? _digitFor(int tab, int cell) {
  if (tab == 0) return digitForIconIndex(cell);
  if (tab == 1) return cell == 9 ? 0 : digitForIconIndex(cell);
  return null;
}

/// Ячейка места номер [i] на вкладке [tab] (для дока — колонка).
int _cellFor(int tab, int i) => tab == 0 ? kPage1FirstCell + i : i;

/// Ключ места [i] на вкладке [tab]: на экранах 1, 2 и в доке — id места,
/// на третьем экране — номер ячейки.
String _slotKey(int tab, int i) => tab == _page3Tab ? 'p3-$i' : kAllIconGroups[tab][i].id;

/// Место [i] на вкладке [tab] отличается от стандартного (другая иконка
/// или своя подпись).
bool _isChangedAt(AppearanceData look, int tab, int i) => tab == _page3Tab
    ? look.isPage3ChangedAt(i)
    : look.isSlotChanged(kAllIconGroups[tab][i]) || look.isIconLabelChanged(look.screens[tab][i]);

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
  late Map<String, String> _userIcons = Map.of(_store.value.userIcons);
  late Map<String, Uint8List> _images = Map.of(_store.value.iconImages);
  late Map<String, String> _labels = Map.of(_store.value.iconLabels);
  late Map<String, String> _slots = Map.of(_store.value.slots);
  late List<String> _page3 = _savedPage3();
  late Map<String, int> _badges = Map.of(_store.value.effectiveBadges);
  late Map<String, HomeFolder> _folders = Map.of(_store.value.effectiveFolders);
  bool _justSaved = false;

  static String _foldersKey(Map<String, HomeFolder> f) =>
      [for (final e in f.entries) '${e.key}:${e.value.name}:${e.value.icons.join(',')}'].join('|');

  List<String> _savedPage3() => [for (final icon in _store.value.page3Icons) icon.id];

  AppearanceData get _draft => _store.value.copyWith(
        userIcons: _userIcons,
        iconImages: _images,
        iconLabels: _labels,
        slots: _slots,
        folders: _folders,
        page3: _page3,
        badges: _badges,
      );

  bool get _dirty =>
      !mapEquals(_userIcons, _store.value.userIcons) ||
      !mapEquals(_images, _store.value.iconImages) ||
      !mapEquals(_labels, _store.value.iconLabels) ||
      !mapEquals(_slots, _store.value.slots) ||
      !listEquals(_draft.page3, _store.value.page3) ||
      !mapEquals(_badges, _store.value.effectiveBadges) ||
      _foldersKey(_folders) != _foldersKey(_store.value.effectiveFolders);

  void _change(VoidCallback fn) => setState(() {
        _justSaved = false;
        fn();
      });

  /// Поставить иконку [iconId] на место [slotId] (экран 1, 2 или док).
  /// Стандартная расстановка не хранится.
  void _place(String slotId, String iconId) {
    if (slotId == iconId) {
      _slots.remove(slotId);
    } else {
      _slots[slotId] = iconId;
    }
  }

  /// Поставить иконку [iconId] на место [i] вкладки [tab].
  void _putAt(int tab, int i, String iconId) {
    if (tab == _page3Tab) {
      _page3[i] = iconId;
    } else {
      _place(kAllIconGroups[tab][i].id, iconId);
    }
  }

  /// Поменять местами иконки мест [a] и [b] текущей вкладки
  /// (перетаскивание на превью).
  void _swap(int a, int b) {
    if (a == b) return;
    final icons = _draft.screens[_tab];
    final iconA = icons[a].id;
    final iconB = icons[b].id;
    _change(() {
      _putAt(_tab, a, iconB);
      _putAt(_tab, b, iconA);
    });
  }

  static String _newUserIconId() =>
      '${AppearanceData.userIconPrefix}${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  /// Куда записать новую картинку для иконки [icon] на месте [i] вкладки
  /// [tab]: у моей иконки меняется её картинка; у стандартной картинку не
  /// трогаем — делается новая моя иконка (с той же подписью) и встаёт на
  /// это место, стандартная освобождается. Вызывать внутри [_change].
  String _imageTargetAt(int tab, int i, HomeIcon icon) {
    if (_userIcons.containsKey(icon.id)) return icon.id;
    final uid = _newUserIconId();
    _userIcons[uid] = icon.id;
    final label = _labels[icon.id];
    if (label != null) _labels[uid] = label;
    // Бейдж — у того, что стоит на этом месте.
    final badge = _badges.remove(icon.id);
    if (badge != null) _badges[uid] = badge;
    _putAt(tab, i, uid);
    return uid;
  }

  // ── действия с местом ──

  Future<void> _openAt(int i) async {
    final tab = _tab;
    final draft = _draft;
    final icon = draft.screens[tab][i];
    if (draft.isFolder(icon)) return _openFolderEditor(tab, i, icon.id);
    final isNotes = icon.id == kNotesIconId;
    final isUser = draft.isUserIcon(icon);
    final onPage3 = tab == _page3Tab;
    final slot = onPage3 ? null : kAllIconGroups[tab][i];
    // Стандартная, вместо которой сделана моя иконка (null — загружена с нуля).
    final base = isUser ? kIconById[draft.userIcons[icon.id]] : icon;
    final labelChanged = !isUser && draft.isIconLabelChanged(icon);

    final String message;
    if (isNotes) {
      message = 'Открывают заметки. Картинку менять нельзя, подпись — можно. '
          'Переставить — зажать и перетащить на превью (только на 3-м экране).';
    } else if (isUser) {
      message = base == null ? 'Моя иконка' : 'Моя иконка (вместо «${base.label}»)';
    } else {
      message = 'Стандартная иконка. Подпись можно поменять. Новая картинка — это новая, '
          'моя иконка: она встанет сюда, а стандартная освободится.';
    }

    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(draft.iconLabel(icon)),
        message: Text(message),
        actions: [
          if (!isNotes)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('standard'),
              child: const Text('Выбрать из готовых'),
            ),
          if (!isNotes)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('image'),
              child: Text(isUser ? 'Заменить картинку' : 'Новая картинка'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('label'),
            child: const Text('Изменить подпись'),
          ),
          if (labelChanged)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('reset-label'),
              child: Text('Вернуть подпись «${icon.label}»'),
            ),
          if (!isNotes)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('badge'),
              child: Text(_badges[icon.id] == null ? 'Добавить бейдж' : 'Бейдж: ${formatBadge(_badges[icon.id]!)}'),
            ),
          if (!onPage3 && draft.isSlotChanged(slot!))
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('reset'),
              child: Text('Вернуть стандартную «${slot.label}»'),
            ),
          if (onPage3 && isUser && base != null)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('reset'),
              child: Text('Вернуть стандартную «${base.label}»'),
            ),
          if (onPage3 && !isNotes)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('remove'),
              child: const Text('Убрать с экрана'),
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
        await _chooseStandard(replaceAt: i);
      case 'image':
        final bytes = await _pickImage();
        if (bytes != null) _change(() => _images[_imageTargetAt(tab, i, icon)] = bytes);
      case 'label':
        await _rename(icon);
      case 'reset-label':
        _change(() => _labels.remove(icon.id));
      case 'badge':
        await _editBadge(icon);
      case 'reset':
        // Моя иконка не удаляется — она остаётся в «Свободных».
        _change(() {
          if (slot != null) {
            _slots.remove(slot.id);
          } else {
            _page3[i] = base!.id;
          }
        });
      case 'remove':
        _change(() => _page3.removeAt(i));
    }
  }

  /// Выбор из готовых (свободные, мои, стандартные): заменить иконку места
  /// [replaceAt] текущей вкладки или (без [replaceAt]) добавить на третий
  /// экран — тогда можно и загрузить новую.
  Future<void> _chooseStandard({int? replaceAt}) async {
    final tab = _tab;
    final draft = _draft;
    final chosen = await showCupertinoModalPopup<Object>(
      context: context,
      builder: (_) => _IconPicker(
        look: draft,
        current: replaceAt == null ? null : draft.screens[tab][replaceAt],
        forPage3: tab == _page3Tab,
        allowNewFolder: tab != _dockTab,
      ),
    );
    if (chosen == null || !mounted) return;
    if (chosen is _NewIcon) {
      await _addNewIcon();
      return;
    }
    if (chosen is _NewFolder) {
      await _addNewFolder(tab, replaceAt);
      return;
    }
    chosen as HomeIcon;
    _change(() {
      if (tab == _page3Tab && replaceAt == null) {
        _page3.add(chosen.id);
      } else {
        _putAt(tab, replaceAt!, chosen.id);
      }
    });
  }

  /// Новая папка на месте [replaceAt] вкладки [tab] (или в конец третьего
  /// экрана): название, потом сразу экран папки, чтобы добавить иконки.
  Future<void> _addNewFolder(int tab, int? replaceAt) async {
    final name = await _askLabel(initial: 'Папка', placeholder: 'Название папки');
    if (name == null || !mounted) return;
    final id = '$kFolderPrefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    late int at;
    _change(() {
      _folders[id] = (name: name.isEmpty ? 'Папка' : name, icons: const <String>[]);
      if (tab == _page3Tab && replaceAt == null) {
        _page3.add(id);
        at = _page3.length - 1;
      } else {
        _putAt(tab, replaceAt!, id);
        at = replaceAt;
      }
    });
    await _openFolderEditor(tab, at, id);
  }

  /// Экран папки: название, иконки внутри, удалить папку.
  Future<void> _openFolderEditor(int tab, int i, String folderId) async {
    await Navigator.of(context).push(CupertinoPageRoute(
      builder: (_) => _FolderEditorScreen(
        folderId: folderId,
        look: () => _draft,
        onChanged: (folder) => _change(() => _folders[folderId] = folder),
        onDelete: () => _change(() {
          _folders.remove(folderId);
          if (tab == _page3Tab) {
            _page3.remove(folderId);
          } else {
            _slots.remove(kAllIconGroups[tab][i].id);
          }
        }),
        createIcon: _createUserIcon,
        editBadge: _editBadge,
      ),
    ));
    if (mounted) setState(() {});
  }

  /// Новая моя иконка (фото и подпись) без места; id или null.
  Future<String?> _createUserIcon() async {
    final bytes = await _pickImage();
    if (bytes == null || !mounted) return null;
    final label = await _askLabel(initial: '', placeholder: 'Например, «Банк»');
    if (label == null || !mounted) return null;
    final uid = _newUserIconId();
    _change(() {
      _userIcons[uid] = '';
      _images[uid] = bytes;
      if (label.isNotEmpty) _labels[uid] = label;
    });
    return uid;
  }

  /// Новая моя иконка на третьем экране: фото, потом подпись.
  Future<void> _addNewIcon() async {
    final bytes = await _pickImage();
    if (bytes == null || !mounted) return;
    final label = await _askLabel(initial: '', placeholder: 'Например, «Банк»');
    if (label == null || !mounted) return;
    _change(() {
      final uid = _newUserIconId();
      _userIcons[uid] = '';
      _images[uid] = bytes;
      if (label.isNotEmpty) _labels[uid] = label;
      _page3.add(uid);
    });
  }

  /// Выбрать фото для иконки (null — отменили или не удалось).
  Future<Uint8List?> _pickImage() async {
    try {
      final bytes = await widget.pickImage(PickPurpose.icon);
      return mounted ? bytes : null;
    } catch (e) {
      if (mounted) await showMessage(context, 'Не удалось открыть фото', '$e');
      return null;
    }
  }

  /// Красный бейдж с числом на иконке: задать, изменить или убрать.
  Future<void> _editBadge(HomeIcon icon) async {
    final current = _badges[icon.id];
    final controller = TextEditingController(text: current?.toString() ?? '');
    final result = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Бейдж'),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Красный кружок с числом на иконке, как непрочитанные на iPhone.'),
              const SizedBox(height: 10),
              CupertinoTextField(
                key: const ValueKey('badge-field'),
                controller: controller,
                autofocus: true,
                placeholder: 'Число, например 882',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Отмена')),
          if (current != null)
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop(''),
              child: const Text('Убрать'),
            ),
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
    final n = int.tryParse(result.trim()) ?? 0;
    _change(() {
      if (n > 0) {
        _badges[icon.id] = n;
      } else {
        _badges.remove(icon.id);
      }
    });
  }

  /// Изменить подпись иконки. Иконка остаётся той же (копия не делается).
  Future<void> _rename(HomeIcon icon) async {
    final draft = _draft;
    final text = await _askLabel(initial: draft.iconLabel(icon), placeholder: icon.label);
    if (text == null || !mounted || text == draft.iconLabel(icon)) return;
    // Пусто или как стандартная — своей подписи нет.
    _change(() {
      if (text.isEmpty || text == icon.label) {
        _labels.remove(icon.id);
      } else {
        _labels[icon.id] = text;
      }
    });
  }

  /// Окно «Подпись иконки» (null — «Отмена»).
  Future<String?> _askLabel({required String initial, required String placeholder}) async {
    final controller = TextEditingController(text: initial);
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
            placeholder: placeholder,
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
    return result?.trim();
  }

  /// Меню иконки, которая нигде не стоит.
  Future<void> _openFree(HomeIcon icon) async {
    final draft = _draft;
    final isUser = draft.isUserIcon(icon);
    final action = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(draft.iconLabel(icon)),
        message: Text(
          '${isUser ? 'Моя' : 'Стандартная'} иконка, сейчас нигде не стоит. Поставить её можно '
          'через «Выбрать из готовых» у нужного места или «+» на 3-м экране.',
        ),
        actions: [
          if (isUser)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('image'),
              child: const Text('Заменить картинку'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('label'),
            child: const Text('Изменить подпись'),
          ),
          if (!isUser && draft.isIconLabelChanged(icon))
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('reset-label'),
              child: Text('Вернуть подпись «${icon.label}»'),
            ),
          if (isUser)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('delete'),
              child: const Text('Удалить иконку'),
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
        final bytes = await _pickImage();
        if (bytes != null) _change(() => _images[icon.id] = bytes);
      case 'label':
        await _rename(icon);
      case 'reset-label':
        _change(() => _labels.remove(icon.id));
      case 'delete':
        _change(() {
          _userIcons.remove(icon.id);
          _images.remove(icon.id);
          _labels.remove(icon.id);
        });
    }
  }

  Future<void> _resetAll() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Сбросить все иконки?'),
        content: const Text(
          'Расстановка вернётся к стандартной, мои иконки удалятся, '
          'добавленные на 3-й экран иконки уберутся (после «Сохранить»).',
        ),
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
        _userIcons = {};
        _images = {};
        _labels = {};
        _slots = {};
        _badges = Map.of(kDefaultBadges);
        _folders = Map.of(kDefaultFolders);
        _page3 = List.of(kDefaultPage3);
      });
    }
  }

  // ── сохранение ──

  /// false — не сохранено (есть повторы).
  Future<bool> _save() async {
    final draft = _draft;
    final dups = draft.duplicates();
    if (dups.isNotEmpty) {
      await showMessage(
        context,
        'Нельзя сохранить',
        'Одна картинка может стоять на экранах только один раз (док не в счёт). Повторяются:\n'
            '${dups.entries.map((e) => '«${draft.iconLabel(e.key)}» — ${_joinPlaces(e.value)}').join('\n')}',
      );
      return false;
    }
    await _store.save(draft.withoutUnplacedFolders());
    if (mounted) {
      setState(() {
        _folders = Map.of(_store.value.effectiveFolders);
        _page3 = _savedPage3();
        _justSaved = true;
      });
    }
    return true;
  }

  Future<void> _onPopBlocked() async {
    final save = await askSaveChanges(context);
    if (save == null || !mounted) return;
    if (save) {
      if (!await _save()) return;
    } else {
      setState(() {
        _userIcons = Map.of(_store.value.userIcons);
        _images = Map.of(_store.value.iconImages);
        _labels = Map.of(_store.value.iconLabels);
        _slots = Map.of(_store.value.slots);
        _badges = Map.of(_store.value.effectiveBadges);
        _folders = Map.of(_store.value.effectiveFolders);
        _page3 = _savedPage3();
      });
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ── экран ──

  String _subtitle(int i, AppearanceData draft, Map<HomeIcon, List<String>> dups) {
    final icon = draft.screens[_tab][i];
    final parts = <String>[];
    // Цифра — первой: самое важное для фокусника и не должна обрезаться.
    final digit = _digitFor(_tab, _cellFor(_tab, i));
    if (digit != null) parts.add('цифра $digit');
    if (icon.id == kNotesIconId) parts.add('открывают заметки');
    if (_tab != _dockTab && draft.isDuplicate(icon, dups)) parts.add('повтор');
    if (draft.isUserIcon(icon)) {
      parts.add('моя иконка');
    } else if (_tab != _page3Tab) {
      final slot = kAllIconGroups[_tab][i];
      if (icon.id != slot.id) parts.add('вместо «${slot.label}»');
    }
    if (!draft.isUserIcon(icon) && draft.isIconLabelChanged(icon)) parts.add('своя подпись');
    if (draft.isFolder(icon)) {
      final n = draft.folderIcons(icon).length;
      parts.add('папка · ${n == 0 ? 'пустая' : _iconsCount(n)}');
    }
    final badge = draft.badgeFor(icon);
    if (badge != null) parts.add('бейдж ${formatBadge(badge)}');
    if (parts.isEmpty || (!_isChangedAt(draft, _tab, i) && icon.id != kNotesIconId && badge == null)) {
      parts.add('стандартная');
    }
    // «стандартная» — только когда у иконки ничего не менялось.
    return parts.join(' · ');
  }

  static String _iconsCount(int n) {
    final mod10 = n % 10, mod100 = n % 100;
    final word = mod10 == 1 && mod100 != 11
        ? 'иконка'
        : (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14) ? 'иконки' : 'иконок');
    return '$n $word';
  }

  String get _hint {
    if (_tab == _page3Tab) {
      return 'Нажмите «+», чтобы добавить иконку. «Нотатки» открывают заметки — '
          'их можно перетащить в любое место этого экрана.';
    }
    if (_showDigits && _tab == _dockTab) return 'В доке цифр нет — они на экранах 1 и 2.';
    return 'Нажмите на иконку, чтобы заменить её или поменять картинку и подпись. '
        'Зажмите и перетащите на другую — они поменяются местами.';
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final dups = draft.duplicates();
    final icons = draft.screens[_tab];
    final free = draft.freeIcons;
    final anyChanged = _userIcons.isNotEmpty ||
        _images.isNotEmpty ||
        _labels.isNotEmpty ||
        !mapEquals(_badges, kDefaultBadges) ||
        _slots.isNotEmpty ||
        draft.isPage3Changed;
    final hasDigits = _tab <= 1;
    final canAdd = _tab == _page3Tab && icons.length < kMaxIconsPerPage;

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
                  duplicateKeys: {for (final d in dups.keys) draft.imageKey(d)},
                  onTap: _openAt,
                  onSwap: _swap,
                  onAdd: canAdd ? () => _chooseStandard() : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 10, 32, 0),
                child: Text(
                  _hint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel),
                ),
              ),
              CupertinoListSection.insetGrouped(
                header: SectionHeader('${kIconGroupNames[_tab]} · ${icons.length}'),
                footer: _tab == _page3Tab && !canAdd
                    ? const SectionFooter('Экран заполнен: на нём 24 иконки.')
                    : null,
                children: [
                  for (var i = 0; i < icons.length; i++) _tile(i, icons[i], draft, dups),
                  if (canAdd)
                    CupertinoListTile.notched(
                      key: const ValueKey('add-icon-tile'),
                      leading: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: CupertinoColors.activeBlue,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(CupertinoIcons.add, size: 18, color: CupertinoColors.white),
                      ),
                      leadingSize: 28,
                      title: const Text('Добавить иконку', style: TextStyle(color: CupertinoColors.activeBlue)),
                      onTap: () => _chooseStandard(),
                    ),
                ],
              ),
              _FreeIconsSection(look: draft, icons: free, onTap: _openFree),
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

  Widget _tile(int i, HomeIcon icon, AppearanceData draft, Map<HomeIcon, List<String>> dups) {
    final duplicate = _tab != _dockTab && draft.isDuplicate(icon, dups);
    return CupertinoListTile.notched(
      key: ValueKey('icon-tile-${_slotKey(_tab, i)}'),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: iconOrFolder(draft, icon, 28, radius: 7, blur: false),
      ),
      leadingSize: 28,
      title: Text(draft.iconLabel(icon)),
      subtitle: Text(
        _subtitle(i, draft, dups),
        style: duplicate ? const TextStyle(color: CupertinoColors.destructiveRed) : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isChangedAt(draft, _tab, i)) _ChangedDot(color: duplicate ? CupertinoColors.destructiveRed : null),
          const CupertinoListTileChevron(),
        ],
      ),
      onTap: () => _openAt(i),
    );
  }
}

/// «Свободные иконки» под списком: стандартные и мои, которые сейчас
/// нигде не стоят.
class _FreeIconsSection extends StatelessWidget {
  const _FreeIconsSection({required this.look, required this.icons, required this.onTap});

  final AppearanceData look;
  final List<HomeIcon> icons;
  final ValueChanged<HomeIcon> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('free-icons'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
            child: SectionHeader('Свободные иконки · ${icons.length}'),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: CupertinoColors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: icons.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    child: Text(
                      'Все иконки стоят на экранах.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: CupertinoColors.secondaryLabel),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, c) => Wrap(
                      children: [
                        for (final icon in icons)
                          _PickerItem(
                            key: ValueKey('free-tile-${icon.id}'),
                            width: c.maxWidth / 4,
                            icon: icon,
                            look: look,
                            selected: false,
                            caption: look.isUserIcon(icon) ? 'моя' : 'стандартная',
                            accent: look.isUserIcon(icon),
                            onTap: () => onTap(icon),
                          ),
                      ],
                    ),
                  ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              'Сюда попадают иконки, которые убрали или заменили. Новая картинка у стандартной '
              'иконки делает новую, мою иконку, а стандартная остаётся здесь.',
              style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel),
            ),
          ),
        ],
      ),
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
              'Повторяются картинки: '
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
/// другую иконку той же вкладки — они поменяются местами. На третьем
/// экране в первой свободной ячейке — «+» ([onAdd]).
class _EditorPreview extends StatelessWidget {
  const _EditorPreview({
    required this.tab,
    required this.look,
    required this.showDigits,
    required this.duplicateKeys,
    required this.onTap,
    required this.onSwap,
    required this.onAdd,
  });

  final int tab;
  final AppearanceData look;
  final bool showDigits;
  /// Ключи картинок, которые повторяются (см. [AppearanceData.imageKey]).
  final Set<String> duplicateKeys;
  final ValueChanged<int> onTap;
  final void Function(int from, int to) onSwap;
  final VoidCallback? onAdd;

  static const double _height = 360;
  static const double _frame = 5;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final m = HomeMetrics(screen, MediaQuery.paddingOf(context));
    final width = _height * screen.width / screen.height;
    // Во сколько раз превью меньше экрана (FittedBox.cover по высоте).
    final scale = (_height - 2 * _frame) / screen.height;
    final isDock = tab == _dockTab;
    final pageTab = isDock ? 0 : tab;
    final screens = look.screens;
    final pageIcons = screens[pageTab];
    final s = m.iconSize;

    Widget label(String text) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: m.labelSize, height: 1.25, letterSpacing: 0, color: const Color(0xFFFFFFFF)),
        );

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

    /// Картинка иконки с отметками: изменена, повтор, цифра, наведение.
    Widget face(int t, int i, {required bool active, int? digit, bool hovered = false}) {
      final icon = screens[t][i];
      final duplicate = active && !isDock && duplicateKeys.contains(look.imageKey(icon));

      return Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(m.iconRadius),
            child: iconOrFolder(look, icon, s, radius: m.iconRadius),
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
                  key: ValueKey('digit-badge-${_slotKey(t, i)}'),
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
          if (look.badgeFor(icon) case final count?)
            Positioned(right: -m.badgeOffset, top: -m.badgeOffset, child: HomeBadge(count: count, m: m)),
          if (duplicate) ring(CupertinoColors.destructiveRed),
          if (hovered) ring(const Color(0xFFFFFFFF)),
          if (_isChangedAt(look, t, i))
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

    /// Место [i] вкладки [t] с иконкой (и подписью, если [withLabel]).
    Widget slotView(int t, int i, {required bool active, required bool withLabel}) {
      final icon = screens[t][i];
      final digit = showDigits && active ? _digitFor(t, _cellFor(t, i)) : null;
      // Когда цифры показаны, остальные иконки приглушены — блок виден сразу.
      final dimmed = showDigits && active && t <= 1 && digit == null;

      Widget body({bool hovered = false}) {
        final content = withLabel
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  face(t, i, active: active, digit: digit, hovered: hovered),
                  SizedBox(height: m.labelGap),
                  label(look.iconLabel(icon)),
                ],
              )
            : face(t, i, active: active, digit: digit, hovered: hovered);
        return Opacity(opacity: dimmed ? 0.45 : 1, child: content);
      }

      if (!active) return body();

      final feedbackSize = s * scale * 1.15;
      return DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data != i,
        onAcceptWithDetails: (d) => onSwap(d.data, i),
        builder: (context, candidates, _) => LongPressDraggable<int>(
          data: i,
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
                child: iconOrFolder(look, icon, feedbackSize, radius: m.iconRadius * scale * 1.15, blur: false),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.25, child: body()),
          child: GestureDetector(
            key: ValueKey('preview-slot-${_slotKey(t, i)}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: body(hovered: candidates.isNotEmpty),
          ),
        ),
      );
    }

    /// «+» в первой свободной ячейке третьего экрана.
    Widget addCell() => GestureDetector(
          key: const ValueKey('preview-add'),
          behavior: HitTestBehavior.opaque,
          onTap: onAdd,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(m.iconRadius),
                  border: Border.all(color: const Color(0xB3FFFFFF), width: s * 0.035),
                ),
                child: Icon(CupertinoIcons.add, size: s * 0.5, color: const Color(0xFFFFFFFF)),
              ),
              SizedBox(height: m.labelGap),
              label('Добавить'),
            ],
          ),
        );

    Widget atCell(int cell, Widget child) => Positioned(
          left: m.columnCenter(cell % 4) - m.labelWidth / 2,
          top: m.rowTop(cell ~/ 4),
          width: m.labelWidth,
          child: child,
        );

    final page = Opacity(
      opacity: isDock ? 0.35 : 1,
      child: Stack(
        children: [
          if (pageTab == 0)
            for (final (col, title) in [(0, 'Погода'), (2, 'Фото')])
              Positioned(
                left: m.widgetCenterX(col) - m.widgetSize / 2,
                top: m.rowTop(0) - m.widgetLift,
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
                      SizedBox(height: m.labelGap + m.widgetLift),
                      label(title),
                    ],
                  ),
                ),
              ),
          for (var i = 0; i < pageIcons.length; i++)
            atCell(_cellFor(pageTab, i), slotView(pageTab, i, active: !isDock, withLabel: true)),
          if (tab == _page3Tab && onAdd != null) atCell(pageIcons.length, addCell()),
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
            left: m.columnCenter(col) - s / 2,
            bottom: m.dockBottom + (m.dockHeight - s) / 2,
            child: Opacity(
              opacity: showDigits && !isDock ? 0.45 : 1,
              child: slotView(_dockTab, col, active: isDock, withLabel: false),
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

/// Ответ окна выбора «загрузить новую иконку».
class _NewIcon {
  const _NewIcon();
}

/// «Выбрать из готовых» / «Добавить иконку»: при добавлении сверху —
/// «Загрузить новую иконку»; дальше свободные иконки (стандартные и мои),
/// мои, все стандартные по экранам; под каждой — где она стоит сейчас.
/// Возвращает выбранную иконку или [_NewIcon]. «Нотатки» выбрать нельзя:
/// они всегда уже стоят на третьем экране.
class _NewFolder {
  const _NewFolder();
}

class _IconPicker extends StatelessWidget {
  const _IconPicker({
    required this.look,
    required this.current,
    required this.forPage3,
    this.allowNewFolder = false,
    this.forFolder = false,
  });

  /// Показать «Новая папка» (экраны 1–3).
  final bool allowNewFolder;

  /// Выбор иконки в папку.
  final bool forFolder;

  final AppearanceData look;

  /// Иконка, которая стоит на месте сейчас (отмечена); null — добавление.
  final HomeIcon? current;

  /// Выбор для третьего экрана.
  final bool forPage3;

  @override
  Widget build(BuildContext context) {
    final where = look.whereIcons();
    final textStyle = CupertinoTheme.of(context).textTheme.textStyle;
    final free = look.freeIcons;
    final mine = look.userIconList;

    Widget item(String keyPrefix, HomeIcon icon, double width) {
      final selected = icon.id == current?.id;
      final disabled = icon.id == kNotesIconId;
      final String caption;
      if (disabled) {
        caption = forFolder ? 'не в папку' : (forPage3 ? 'уже на экране' : 'только Экран 3');
      } else if (selected) {
        caption = 'здесь';
      } else {
        caption = where[icon.id] == null ? 'свободна' : _joinPlaces(where[icon.id]!);
      }
      return _PickerItem(
        key: ValueKey('$keyPrefix-${icon.id}'),
        width: width,
        icon: icon,
        look: look,
        selected: selected,
        caption: caption,
        accent: selected || where[icon.id] == null,
        onTap: disabled ? null : () => Navigator.of(context).pop(icon),
      );
    }

    Widget section(String title, String keyPrefix, List<HomeIcon> icons) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: SectionHeader(title),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, c) => Wrap(
                  children: [for (final icon in icons) item(keyPrefix, icon, c.maxWidth / 4)],
                ),
              ),
            ),
          ],
        );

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
                    Text(
                      forFolder ? 'Добавить в папку' : (current == null ? 'Добавить иконку' : 'Выбрать иконку'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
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
                    if (current == null || allowNewFolder)
                      CupertinoListSection.insetGrouped(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        children: [
                          if (allowNewFolder)
                            CupertinoListTile.notched(
                              key: const ValueKey('new-folder'),
                              leading: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: CupertinoColors.systemGrey,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(CupertinoIcons.square_grid_2x2, size: 18, color: CupertinoColors.white),
                              ),
                              leadingSize: 30,
                              title: const Text('Новая папка'),
                              subtitle: const Text('Название и иконки внутри'),
                              trailing: const CupertinoListTileChevron(),
                              onTap: () => Navigator.of(context).pop(const _NewFolder()),
                            ),
                          if (current == null)
                          CupertinoListTile.notched(
                            key: const ValueKey('new-icon'),
                            leading: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: CupertinoColors.activeBlue,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(CupertinoIcons.photo, size: 18, color: CupertinoColors.white),
                            ),
                            leadingSize: 30,
                            title: const Text('Загрузить новую иконку'),
                            subtitle: const Text('Своё фото и подпись'),
                            trailing: const CupertinoListTileChevron(),
                            onTap: () => Navigator.of(context).pop(const _NewIcon()),
                          ),
                        ],
                      ),
                    if (current == null || allowNewFolder)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
                        child: Text(
                          'или выберите готовую:',
                          style: TextStyle(fontSize: 13, color: CupertinoColors.secondaryLabel),
                        ),
                      ),
                    if (free.isNotEmpty) section('Свободные', 'free-icon', free),
                    if (mine.isNotEmpty) section('Мои иконки', 'user-icon', mine),
                    for (var g = 0; g < kAllIconGroups.length; g++)
                      section('Стандартные · ${kIconGroupNames[g]}', 'std-icon', kAllIconGroups[g]),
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

/// Иконка с подписью и строкой «где стоит» — для окна выбора и
/// «Свободных иконок».
class _PickerItem extends StatelessWidget {
  const _PickerItem({
    super.key,
    required this.width,
    required this.icon,
    required this.look,
    required this.selected,
    required this.caption,
    required this.onTap,
    this.accent = false,
  });

  final double width;
  final HomeIcon icon;
  final AppearanceData look;
  final bool selected;
  final String caption;

  /// null — выбрать нельзя (иконка приглушена).
  final VoidCallback? onTap;

  /// Подпись синим (свободна / здесь / моя).
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: disabled ? 0.4 : 1,
        child: SizedBox(
          width: width,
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
                    child: iconOrFolder(look, icon, 50, radius: 11, blur: false),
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
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: accent ? CupertinoColors.activeBlue : CupertinoColors.secondaryLabel,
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

/// Экран папки: название, иконки внутри (до 9; порядок — как в папке),
/// добавить готовую или новую иконку, убрать иконку (станет свободной),
/// удалить папку. Правки сразу идут в черновик редактора — сохраняются
/// его кнопкой «Сохранить».
class _FolderEditorScreen extends StatefulWidget {
  const _FolderEditorScreen({
    required this.folderId,
    required this.look,
    required this.onChanged,
    required this.onDelete,
    required this.createIcon,
    required this.editBadge,
  });

  final String folderId;
  final AppearanceData Function() look;
  final ValueChanged<HomeFolder> onChanged;
  final VoidCallback onDelete;
  final Future<String?> Function() createIcon;
  final Future<void> Function(HomeIcon icon) editBadge;

  @override
  State<_FolderEditorScreen> createState() => _FolderEditorScreenState();
}

class _FolderEditorScreenState extends State<_FolderEditorScreen> {
  late final HomeFolder _initial = widget.look().effectiveFolders[widget.folderId]!;
  late final TextEditingController _name = TextEditingController(text: _initial.name);
  late final List<String> _icons = List.of(_initial.icons);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _push() {
    final name = _name.text.trim();
    widget.onChanged((name: name.isEmpty ? 'Папка' : name, icons: List.of(_icons)));
    setState(() {});
  }

  Future<void> _add() async {
    final look = widget.look();
    final chosen = await showCupertinoModalPopup<Object>(
      context: context,
      builder: (_) => _IconPicker(look: look, current: null, forPage3: false, forFolder: true),
    );
    if (chosen == null || !mounted) return;
    String? id;
    if (chosen is _NewIcon) {
      id = await widget.createIcon();
    } else if (chosen is HomeIcon) {
      id = chosen.id;
    }
    if (id == null || !mounted || _icons.contains(id)) return;
    _icons.add(id);
    _push();
  }

  Future<void> _delete() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Удалить папку?'),
        content: const Text('Иконки из неё станут свободными — их можно будет поставить куда угодно.'),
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
    if (ok != true || !mounted) return;
    widget.onDelete();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look();
    final folder = look.iconFor(widget.folderId) ?? (id: widget.folderId, asset: '', label: _name.text);
    final dups = look.duplicates();
    final canAdd = _icons.length < kMaxIconsPerFolder;

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: const CupertinoNavigationBar(middle: Text('Папка')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Center(child: iconOrFolder(look, folder, 84, radius: 19, blur: false)),
            const SizedBox(height: 18),
            const Padding(padding: EdgeInsets.only(left: 16, bottom: 6), child: SectionHeader('Название')),
            CupertinoTextField(
              key: const ValueKey('folder-name'),
              controller: _name,
              placeholder: 'Название папки',
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
              onChanged: (_) => _push(),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 6),
              child: SectionHeader('Иконки в папке · ${_icons.length} из $kMaxIconsPerFolder'),
            ),
            Container(
              decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  ReorderableList(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _icons.length,
                    onReorder: (from, to) {
                      if (to > from) to -= 1;
                      _icons.insert(to, _icons.removeAt(from));
                      _push();
                    },
                    itemBuilder: (context, i) {
                      final icon = look.iconFor(_icons[i]);
                      if (icon == null) return SizedBox(key: ValueKey('missing-$i'));
                      final badge = look.badgeFor(icon);
                      final duplicate = look.isDuplicate(icon, dups);
                      return Container(
                        key: ValueKey('folder-icon-${icon.id}'),
                        color: CupertinoColors.white,
                        child: CupertinoListTile.notched(
                          leading: iconOrFolder(look, icon, 28, radius: 7, blur: false),
                          leadingSize: 28,
                          onTap: () async {
                            await widget.editBadge(icon);
                            if (mounted) setState(() {});
                          },
                          title: Text(look.iconLabel(icon)),
                          subtitle: Text(
                            [
                              if (duplicate) 'повтор',
                              if (badge != null) 'бейдж ${formatBadge(badge)}',
                              if (!duplicate && badge == null) look.isUserIcon(icon) ? 'моя иконка' : 'стандартная',
                            ].join(' · '),
                            style: duplicate ? const TextStyle(color: CupertinoColors.destructiveRed) : null,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CupertinoButton(
                                key: ValueKey('folder-remove-$i'),
                                padding: const EdgeInsets.all(6),
                                minimumSize: Size.zero,
                                onPressed: () {
                                  _icons.removeAt(i);
                                  _push();
                                },
                                child: const Icon(CupertinoIcons.minus_circle_fill,
                                    color: CupertinoColors.destructiveRed, size: 22),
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
                  if (canAdd)
                    CupertinoListTile.notched(
                      key: const ValueKey('folder-add'),
                      leading: const Icon(CupertinoIcons.add_circled_solid, color: CupertinoColors.activeBlue, size: 26),
                      title: const Text('Добавить иконку', style: TextStyle(color: CupertinoColors.activeBlue)),
                      onTap: _add,
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 18),
              child: SectionFooter(
                'Порядок — как в папке. Убранная иконка станет свободной. Нажмите на иконку, чтобы '
                'поставить ей бейдж; бейдж папки — сумма бейджей иконок внутри.',
              ),
            ),
            Container(
              decoration: BoxDecoration(color: CupertinoColors.white, borderRadius: BorderRadius.circular(12)),
              child: CupertinoListTile.notched(
                key: const ValueKey('folder-delete'),
                leading: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
                title: const Text('Удалить папку', style: TextStyle(color: CupertinoColors.destructiveRed)),
                onTap: _delete,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
