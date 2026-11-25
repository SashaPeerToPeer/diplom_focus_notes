import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

import 'appearance.dart';
import 'home_defaults.dart';
import 'icons_editor_screen.dart';
import 'image_pick.dart';
import 'settings_ui.dart';

/// «Доп. настройки»: обои, фото в виджете на первом экране, переход
/// к редактору иконок.
///
/// Изменения применяются только по кнопке «Сохранить»; при уходе без
/// сохранения экран спрашивает, что делать. «Сбросить» возвращает
/// значение из home_defaults.dart (тоже после сохранения).
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key, this.pickImage = pickImageFromGallery});

  /// Выбор картинки; в тестах подменяется.
  final ImagePickFn pickImage;

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  final AppearanceStore _store = AppearanceStore.instance;

  late Uint8List? _wallpaper = _store.value.wallpaper;
  late Uint8List? _photo = _store.value.photoWidget;
  bool _justSaved = false;

  bool get _dirty => _wallpaper != _store.value.wallpaper || _photo != _store.value.photoWidget;

  AppearanceData get _draft => _store.value.copyWith(wallpaper: _wallpaper, photoWidget: _photo);

  Future<void> _pick(PickPurpose purpose) async {
    Uint8List? bytes;
    try {
      bytes = await widget.pickImage(purpose);
    } catch (e) {
      if (mounted) await showMessage(context, 'Не удалось открыть фото', '$e');
      return;
    }
    if (bytes == null || !mounted) return;
    setState(() {
      _justSaved = false;
      if (purpose == PickPurpose.wallpaper) {
        _wallpaper = bytes;
      } else {
        _photo = bytes;
      }
    });
  }

  Future<void> _save() async {
    await _store.save(_draft);
    if (!mounted) return;
    setState(() => _justSaved = true);
  }

  Future<void> _onPopBlocked() async {
    final save = await askSaveChanges(context);
    if (save == null || !mounted) return;
    if (save) await _save();
    if (!mounted) return;
    setState(() {
      _wallpaper = _store.value.wallpaper;
      _photo = _store.value.photoWidget;
    });
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final screen = MediaQuery.sizeOf(context);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onPopBlocked();
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemGroupedBackground,
        navigationBar: CupertinoNavigationBar(
          middle: const Text('Доп. настройки'),
          trailing: SaveNavButton(dirty: _dirty, justSaved: _justSaved, onSave: _save),
        ),
        child: SafeArea(
          child: ListView(
            children: [
              CupertinoListSection.insetGrouped(
                header: const SectionHeader('Обои'),
                footer: const SectionFooter(
                  'Фото подгоняется под любой экран: заполняет его целиком и обрезается '
                  'по краям, как обои на iPhone. Те же обои — на экране блокировки.',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _WallpaperPreview(image: draft.wallpaperImage, screen: screen),
                        const SizedBox(height: 10),
                        StateCaption(
                          custom: draft.hasCustomWallpaper,
                          defaultText: 'Стандартные обои',
                          customText: 'Своё фото',
                        ),
                        const SizedBox(height: 12),
                        PickResetButtons(
                          pickLabel: 'Выбрать фото',
                          onPick: () => _pick(PickPurpose.wallpaper),
                          onReset: draft.hasCustomWallpaper
                              ? () => setState(() {
                                    _justSaved = false;
                                    _wallpaper = null;
                                  })
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const SectionHeader('Фото на 1-м экране'),
                footer: const SectionFooter('Большое фото в виджете «Фото» рядом с «Погодой». '
                    'Обрезается до квадрата по центру.'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: SizedBox.square(
                            dimension: 168,
                            child: Image(
                              key: const ValueKey('photo-widget-preview'),
                              image: draft.photoWidgetImage,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        StateCaption(
                          custom: draft.hasCustomPhotoWidget,
                          defaultText: 'Стандартное фото',
                          customText: 'Своё фото',
                        ),
                        const SizedBox(height: 12),
                        PickResetButtons(
                          pickLabel: 'Выбрать фото',
                          onPick: () => _pick(PickPurpose.photoWidget),
                          onReset: draft.hasCustomPhotoWidget
                              ? () => setState(() {
                                    _justSaved = false;
                                    _photo = null;
                                  })
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const SectionHeader('Иконки'),
                children: [
                  ValueListenableBuilder<AppearanceData>(
                    valueListenable: _store,
                    builder: (context, look, _) {
                      final changed = [
                        for (final group in kAllIconGroups)
                          for (final slot in group)
                            if (look.isSlotChanged(slot)) slot,
                      ].length;
                      return CupertinoListTile.notched(
                        leading: const Icon(CupertinoIcons.square_grid_2x2, color: CupertinoColors.activeBlue),
                        title: const Text('Иконки на экранах'),
                        subtitle: Text(changed == 0 ? 'Все стандартные' : 'Изменено: $changed'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute(builder: (_) => IconsEditorScreen(pickImage: widget.pickImage)),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Превью обоев в пропорциях текущего экрана, с контурами иконок и дока —
/// видно, как фото обрежется и как будет смотреться за иконками.
class _WallpaperPreview extends StatelessWidget {
  const _WallpaperPreview({required this.image, required this.screen});

  final ImageProvider image;
  final Size screen;

  @override
  Widget build(BuildContext context) {
    const height = 300.0;
    final width = height * screen.width / screen.height;
    final s = width / 414; // масштаб относительно эталонного экрана

    Widget ghostIcon() => Container(
          width: 40 * s * 1.45,
          height: 40 * s * 1.45,
          decoration: BoxDecoration(
            color: const Color(0x55FFFFFF),
            borderRadius: BorderRadius.circular(13 * s * 1.45),
          ),
        );

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFF1C1C1E), width: 4),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(key: const ValueKey('wallpaper-preview'), image: image, fit: BoxFit.cover),
            Padding(
              padding: EdgeInsets.fromLTRB(16 * s, 40 * s, 16 * s, 0),
              child: Column(
                children: [
                  for (var r = 0; r < 4; r++)
                    Padding(
                      padding: EdgeInsets.only(bottom: 34 * s),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [for (var c = 0; c < 4; c++) ghostIcon()],
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 8 * s,
              right: 8 * s,
              bottom: 10 * s,
              child: Container(
                height: 70 * s,
                decoration: BoxDecoration(
                  color: const Color(0x44FFFFFF),
                  borderRadius: BorderRadius.circular(24 * s),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
