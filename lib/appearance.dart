import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_defaults.dart';

/// Пользовательское оформление поверх значений из home_defaults.dart:
/// свои обои, фото в виджете, картинки и подписи иконок.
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
  });

  final Uint8List? wallpaper;
  final Uint8List? photoWidget;

  /// Свои картинки иконок: id иконки → байты картинки.
  final Map<String, Uint8List> iconImages;

  /// Свои подписи иконок: id иконки → подпись.
  final Map<String, String> iconLabels;

  static const AppearanceData empty = AppearanceData();

  static const Object _keep = Object();

  /// [wallpaper] и [photoWidget] можно передать `null`, чтобы сбросить.
  AppearanceData copyWith({
    Object? wallpaper = _keep,
    Object? photoWidget = _keep,
    Map<String, Uint8List>? iconImages,
    Map<String, String>? iconLabels,
  }) {
    return AppearanceData(
      wallpaper: identical(wallpaper, _keep) ? this.wallpaper : wallpaper as Uint8List?,
      photoWidget: identical(photoWidget, _keep) ? this.photoWidget : photoWidget as Uint8List?,
      iconImages: iconImages ?? this.iconImages,
      iconLabels: iconLabels ?? this.iconLabels,
    );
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

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value = AppearanceData(
      wallpaper: _decodeBytes(prefs.getString(_kWallpaper)),
      photoWidget: _decodeBytes(prefs.getString(_kPhotoWidget)),
      iconImages: _decodeMap(prefs.getString(_kIconImages), _decodeBytes),
      iconLabels: _decodeMap(prefs.getString(_kIconLabels), (s) => s),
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
