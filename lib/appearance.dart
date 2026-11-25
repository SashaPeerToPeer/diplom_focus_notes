import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_defaults.dart';

/// Пользовательское оформление поверх значений из home_defaults.dart:
/// свои обои, фото в виджете, расстановка иконок, картинки и подписи.
///
/// Места (слоты) — это ячейки экранов из home_defaults.dart; у места
/// постоянный id = id стандартной иконки этого места. Цифра для фокуса
/// привязана к месту, а не к иконке: если на место «Годинника» поставить
/// FaceTime, FaceTime будет давать цифру «Годинника».
/// Своя картинка и подпись привязаны к иконке и переезжают вместе с ней.
///
/// Чего здесь нет, берётся по умолчанию. «Сбросить» = убрать значение
/// отсюда. Картинки хранятся байтами (уже уменьшенными и сжатыми при
/// выборе), поэтому переживают перезапуск и не зависят от файлов на
/// телефоне.
@immutable
class AppearanceData {
  const AppearanceData({
    this.wallpaper,
    this.photoWidget,
    this.iconImages = const {},
    this.iconLabels = const {},
    this.slots = const {},
  });

  final Uint8List? wallpaper;
  final Uint8List? photoWidget;

  /// Свои картинки иконок: id иконки → байты картинки.
  final Map<String, Uint8List> iconImages;

  /// Свои подписи иконок: id иконки → подпись.
  final Map<String, String> iconLabels;

  /// Расстановка: id места → id иконки, которая там стоит (только то,
  /// что отличается от стандартной расстановки).
  final Map<String, String> slots;

  static const AppearanceData empty = AppearanceData();

  static const Object _keep = Object();

  /// [wallpaper] и [photoWidget] можно передать `null`, чтобы сбросить.
  AppearanceData copyWith({
    Object? wallpaper = _keep,
    Object? photoWidget = _keep,
    Map<String, Uint8List>? iconImages,
    Map<String, String>? iconLabels,
    Map<String, String>? slots,
  }) {
    return AppearanceData(
      wallpaper: identical(wallpaper, _keep) ? this.wallpaper : wallpaper as Uint8List?,
      photoWidget: identical(photoWidget, _keep) ? this.photoWidget : photoWidget as Uint8List?,
      iconImages: iconImages ?? this.iconImages,
      iconLabels: iconLabels ?? this.iconLabels,
      slots: slots ?? this.slots,
    );
  }

  /// Иконка, которая стоит на месте [slot] (по умолчанию — сама [slot]).
  HomeIcon placed(HomeIcon slot) => kIconById[slots[slot.id]] ?? slot;

  /// На месте стоит не стандартная иконка или у иконки своя картинка/подпись.
  bool isSlotChanged(HomeIcon slot) {
    final icon = placed(slot);
    return icon.id != slot.id || isIconChanged(icon);
  }

  /// Иконки, которые стоят больше одного раза на экранах 1–3 (док не
  /// считается): иконка → названия экранов, где она стоит.
  Map<HomeIcon, List<String>> duplicates() {
    final where = <String, List<String>>{};
    for (var g = 0; g < 3; g++) {
      for (final slot in kAllIconGroups[g]) {
        where.putIfAbsent(placed(slot).id, () => []).add(kIconGroupNames[g]);
      }
    }
    return {
      for (final e in where.entries)
        if (e.value.length > 1) kIconById[e.key]!: e.value,
    };
  }

  ImageProvider get wallpaperImage => _image(wallpaper, kDefaultWallpaperAsset);
  ImageProvider get photoWidgetImage => _image(photoWidget, kDefaultPhotoWidgetAsset);
  ImageProvider iconImage(HomeIcon icon) => _image(iconImages[icon.id], icon.asset);
  String iconLabel(HomeIcon icon) => iconLabels[icon.id] ?? icon.label;

  bool get hasCustomWallpaper => wallpaper != null;
  bool get hasCustomPhotoWidget => photoWidget != null;
  bool isIconImageChanged(HomeIcon icon) => iconImages.containsKey(icon.id);
  bool isIconLabelChanged(HomeIcon icon) => iconLabels.containsKey(icon.id);
  bool isIconChanged(HomeIcon icon) => isIconImageChanged(icon) || isIconLabelChanged(icon);

  static ImageProvider _image(Uint8List? bytes, String asset) {
    if (bytes != null) return MemoryImage(bytes);
    return AssetImage(asset);
  }
}

/// Текущее оформление. Экраны слушают его и перерисовываются после
/// сохранения настроек.
class AppearanceStore extends ValueNotifier<AppearanceData> {
  AppearanceStore._() : super(AppearanceData.empty);

  static final AppearanceStore instance = AppearanceStore._();

  static const String _kWallpaper = 'appearance_wallpaper';
  static const String _kPhotoWidget = 'appearance_photo_widget';
  static const String _kIconImages = 'appearance_icon_images';
  static const String _kIconLabels = 'appearance_icon_labels';
  static const String _kSlots = 'appearance_slots';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value = AppearanceData(
      wallpaper: _decodeBytes(prefs.getString(_kWallpaper)),
      photoWidget: _decodeBytes(prefs.getString(_kPhotoWidget)),
      iconImages: _decodeMap(prefs.getString(_kIconImages), _decodeBytes),
      iconLabels: _decodeMap(prefs.getString(_kIconLabels), (s) => s),
      // Неизвестные id (иконку убрали из home_defaults.dart) пропускаем.
      slots: _decodeMap(prefs.getString(_kSlots), (s) => kIconById.containsKey(s) ? s : null),
    );
  }

  Future<void> save(AppearanceData data) async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> put(String key, String? v) =>
        v == null ? prefs.remove(key) : prefs.setString(key, v);

    await put(_kWallpaper, data.wallpaper == null ? null : base64Encode(data.wallpaper!));
    await put(_kPhotoWidget, data.photoWidget == null ? null : base64Encode(data.photoWidget!));
    await put(
      _kIconImages,
      data.iconImages.isEmpty ? null : jsonEncode(data.iconImages.map((k, v) => MapEntry(k, base64Encode(v)))),
    );
    await put(_kIconLabels, data.iconLabels.isEmpty ? null : jsonEncode(data.iconLabels));
    await put(_kSlots, data.slots.isEmpty ? null : jsonEncode(data.slots));
    value = data;
  }

  static Uint8List? _decodeBytes(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return base64Decode(s);
    } on FormatException {
      return null;
    }
  }

  static Map<String, T> _decodeMap<T extends Object>(String? json, T? Function(String) decode) {
    if (json == null || json.isEmpty) return const {};
    try {
      final raw = jsonDecode(json) as Map<String, dynamic>;
      return {
        for (final e in raw.entries)
          if (e.value is String && decode(e.value as String) != null) e.key: decode(e.value as String)!,
      };
    } on FormatException {
      return const {};
    }
  }
}
