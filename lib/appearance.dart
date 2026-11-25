import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_defaults.dart';

/// Пользовательское оформление поверх значений из home_defaults.dart:
/// свои обои, фото в виджете, расстановка иконок и «мои» иконки.
///
/// Места (слоты) — это ячейки экранов из home_defaults.dart; у места
/// постоянный id = id стандартной иконки этого места. Цифра для фокуса
/// привязана к месту, а не к иконке: если на место «Годинника» поставить
/// FaceTime, FaceTime будет давать цифру «Годинника».
///
/// Иконка — это картинка. Подпись — просто надпись под ней: её можно
/// поменять у любой иконки (например, перевести), иконка остаётся той же.
/// Картинку стандартной иконки не меняют: новая картинка — это новая,
/// «моя» иконка ([userIcons]); она встаёт на это место, а стандартная
/// освобождается. Мои иконки можно и загрузить с нуля. Повтором считается
/// одна и та же картинка дважды на экранах 1–3.
///
/// Третий экран устроен иначе: цифр там нет, поэтому это просто список
/// иконок по порядку ячеек ([page3]); на него можно добавлять иконки.
/// «Нотатки» всегда стоят там ровно один раз — только они открывают
/// заметки. Их картинку менять нельзя (по ней их узнают), подпись можно —
/// она хранится у самих «Нотаток», копия не делается.
///
/// Папки ([folders]) стоят на экранах 1–3 как иконки (их id в [slots] и
/// [page3]); внутри — до 9 иконок. Бейдж папки — сумма бейджей внутри.
/// Иконка в папке считается стоящей на том же экране (для повторов).
///
/// Чего здесь нет, берётся по умолчанию. Картинки хранятся байтами (уже
/// уменьшенными и сжатыми при выборе), поэтому переживают перезапуск и
/// не зависят от файлов на телефоне.
@immutable
class AppearanceData {
  const AppearanceData({
    this.wallpaper,
    this.photoWidget,
    this.userIcons = const {},
    this.iconImages = const {},
    this.iconLabels = const {},
    this.slots = const {},
    this.page3,
    this.badges,
    this.folders,
  });

  final Uint8List? wallpaper;
  final Uint8List? photoWidget;

  /// «Мои» иконки: id → id стандартной иконки, вместо которой сделана
  /// ('' — загружена с нуля). Картинка — в [iconImages].
  final Map<String, String> userIcons;

  /// Картинки «моих» иконок: id → байты картинки.
  final Map<String, Uint8List> iconImages;

  /// Свои подписи любых иконок: id → подпись.
  final Map<String, String> iconLabels;

  /// Расстановка: id места → id иконки, которая там стоит (только то,
  /// что отличается от стандартной расстановки).
  final Map<String, String> slots;

  /// Иконки третьего экрана по порядку ячеек (id). null — как в
  /// home_defaults.dart.
  final List<String>? page3;

  /// Бейджи: id иконки → число. null — как в home_defaults.dart
  /// ([kDefaultBadges]).
  final Map<String, int>? badges;

  /// Папки: id → название и иконки. null — как в home_defaults.dart
  /// ([kDefaultFolders]).
  final Map<String, HomeFolder>? folders;

  static const AppearanceData empty = AppearanceData();

  static const Object _keep = Object();

  /// Префикс id «моих» иконок.
  static const String userIconPrefix = 'u_';

  /// [wallpaper], [photoWidget] и [page3] можно передать `null`, чтобы
  /// сбросить.
  AppearanceData copyWith({
    Object? wallpaper = _keep,
    Object? photoWidget = _keep,
    Map<String, String>? userIcons,
    Map<String, Uint8List>? iconImages,
    Map<String, String>? iconLabels,
    Map<String, String>? slots,
    Object? page3 = _keep,
    Object? badges = _keep,
    Object? folders = _keep,
  }) {
    final users = userIcons ?? this.userIcons;
    final newFolders = identical(folders, _keep) ? this.folders : normalizeFolders(folders as Map<String, HomeFolder>?);
    return AppearanceData(
      wallpaper: identical(wallpaper, _keep) ? this.wallpaper : wallpaper as Uint8List?,
      photoWidget: identical(photoWidget, _keep) ? this.photoWidget : photoWidget as Uint8List?,
      userIcons: users,
      iconImages: iconImages ?? this.iconImages,
      iconLabels: iconLabels ?? this.iconLabels,
      slots: slots ?? this.slots,
      page3: identical(page3, _keep)
          ? this.page3
          : normalizePage3(page3 as List<String>?, users, newFolders ?? kDefaultFolders),
      badges: identical(badges, _keep) ? this.badges : normalizeBadges(badges as Map<String, int>?),
      folders: newFolders,
    );
  }

  static const List<String> _defaultPage3 = kDefaultPage3;

  /// Подпись моей иконки, загруженной с нуля, если своей нет.
  static const String newIconLabel = 'Иконка';

  /// Иконка по id: стандартная, «моя» или папка (null — такой нет).
  /// У папки картинки нет (asset пустой), подпись — её название.
  static HomeIcon? iconById(String? id, Map<String, String> userIcons,
      [Map<String, HomeFolder> folders = const {}]) {
    if (id == null) return null;
    final folder = folders[id];
    if (folder != null) return (id: id, asset: '', label: folder.name);
    final standard = kIconById[id];
    if (standard != null) return standard;
    final baseId = userIcons[id];
    if (baseId == null) return null;
    final base = kIconById[baseId];
    // Картинка моей иконки всегда своя; asset — только запасной.
    return (id: id, asset: base?.asset ?? kPage1Icons.first.asset, label: base?.label ?? newIconLabel);
  }

  HomeIcon? iconFor(String? id) => iconById(id, userIcons, effectiveFolders);

  /// Папки с учётом стандартных.
  Map<String, HomeFolder> get effectiveFolders => folders ?? kDefaultFolders;

  /// Это папка.
  bool isFolder(HomeIcon icon) => effectiveFolders.containsKey(icon.id);

  /// Иконки в папке [folder] по порядку.
  List<HomeIcon> folderIcons(HomeIcon folder) => [
        for (final id in effectiveFolders[folder.id]?.icons ?? const <String>[])
          if (iconById(id, userIcons) case final icon?) icon,
      ];

  /// Папки в порядке: только известные иконки внутри (без «Нотаток» и
  /// папок), не больше 9; совпадает со стандартными — null.
  static Map<String, HomeFolder>? normalizeFolders(Map<String, HomeFolder>? map) {
    if (map == null) return null;
    final clean = <String, HomeFolder>{
      for (final e in map.entries)
        e.key: (
          name: e.value.name,
          icons: [
            for (final id in e.value.icons)
              if (id != kNotesIconId && !id.startsWith(kFolderPrefix)) id,
          ].take(kMaxIconsPerFolder).toList(),
        ),
    };
    final same = clean.length == kDefaultFolders.length &&
        clean.entries.every((e) {
          final d = kDefaultFolders[e.key];
          return d != null && d.name == e.value.name && listEquals(d.icons, e.value.icons);
        });
    return same ? null : clean;
  }

  /// Без папок, которые нигде не стоят (их иконки становятся свободными).
  AppearanceData withoutUnplacedFolders() {
    final placedIds = {for (final screen in screens) for (final icon in screen) icon.id};
    final kept = {
      for (final e in effectiveFolders.entries)
        if (placedIds.contains(e.key)) e.key: e.value,
    };
    if (kept.length == effectiveFolders.length) return this;
    return copyWith(folders: kept);
  }

  /// Приводит список третьего экрана в порядок: только известные иконки,
  /// без повторов «Нотаток» и не больше 24; если «Нотаток» нет — они
  /// встают в первую ячейку. Совпадает со стандартным — null.
  static List<String>? normalizePage3(List<String>? ids,
      [Map<String, String> userIcons = const {}, Map<String, HomeFolder> folders = kDefaultFolders]) {
    if (ids == null) return null;
    final out = <String>[];
    for (final id in ids) {
      if (iconById(id, userIcons, folders) == null) continue;
      if ((id == kNotesIconId || folders.containsKey(id)) && out.contains(id)) continue;
      out.add(id);
    }
    if (!out.contains(kNotesIconId)) out.insert(0, kNotesIconId);
    if (out.length > kMaxIconsPerPage) out.removeRange(kMaxIconsPerPage, out.length);
    return listEquals(out, _defaultPage3) ? null : out;
  }

  /// Иконки третьего экрана по порядку ячеек.
  List<HomeIcon> get page3Icons =>
      [for (final id in page3 ?? _defaultPage3) if (iconFor(id) case final icon?) icon];

  /// Третий экран отличается от стандартного (состав или порядок).
  bool get isPage3Changed => page3 != null;

  /// В ячейке [i] третьего экрана не та иконка, что стандартно (или у
  /// «Нотаток» своя подпись).
  bool isPage3ChangedAt(int i) =>
      i >= _defaultPage3.length ||
      _defaultPage3[i] != page3Icons[i].id ||
      isIconLabelChanged(page3Icons[i]) ||
      (isFolder(page3Icons[i]) && folders != null);

  /// Сколько мест на всех экранах отличается от стандартных.
  int get changedCount {
    var n = 0;
    for (final group in [kPage1Icons, kPage2Icons, kDockIcons]) {
      for (final slot in group) {
        if (isSlotChanged(slot) || isIconLabelChanged(placed(slot))) n++;
      }
    }
    for (var i = 0; i < page3Icons.length; i++) {
      if (isPage3ChangedAt(i)) n++;
    }
    return n;
  }

  /// Иконки, которые стоят на местах [slots] (экран 1, 2 или док).
  List<HomeIcon> placedAll(List<HomeIcon> slots) => [for (final s in slots) placed(s)];

  /// Иконка, которая стоит на месте [slot] (по умолчанию — сама [slot]).
  HomeIcon placed(HomeIcon slot) => iconFor(slots[slot.id]) ?? slot;

  /// На месте стоит не стандартная для него иконка.
  bool isSlotChanged(HomeIcon slot) => placed(slot).id != slot.id;

  /// Иконки каждого экрана по порядку: Экран 1, Экран 2, Экран 3, Док.
  List<List<HomeIcon>> get screens => [
        placedAll(kPage1Icons),
        placedAll(kPage2Icons),
        page3Icons,
        placedAll(kDockIcons),
      ];

  /// Иконки экранов, где вместо папки — иконки из неё (для повторов и
  /// «где стоит»).
  List<List<HomeIcon>> get screensWithFolderContents => [
        for (final screen in screens)
          [
            for (final icon in screen)
              if (isFolder(icon)) ...folderIcons(icon) else icon,
          ],
      ];

  /// Где стоит каждая иконка: id → названия экранов (с доком). Иконка в
  /// папке — там, где папка.
  Map<String, List<String>> whereIcons() {
    final where = <String, List<String>>{};
    final all = screensWithFolderContents;
    for (var g = 0; g < all.length; g++) {
      for (final icon in all[g]) {
        where.putIfAbsent(icon.id, () => []).add(kIconGroupNames[g]);
      }
    }
    return where;
  }

  /// «Мои» иконки в порядке создания.
  List<HomeIcon> get userIconList => [for (final id in userIcons.keys) if (iconFor(id) case final icon?) icon];

  /// Иконки, которые сейчас нигде не стоят: сначала стандартные (по
  /// порядку экранов), потом «мои».
  List<HomeIcon> get freeIcons {
    final where = whereIcons();
    return [
      for (final group in kAllIconGroups)
        for (final icon in group)
          if (!where.containsKey(icon.id)) icon,
      for (final icon in userIconList)
        if (!where.containsKey(icon.id)) icon,
    ];
  }

  /// Ключ картинки иконки: одинаковый — одна и та же картинка.
  String imageKey(HomeIcon icon) {
    final bytes = iconImages[icon.id];
    if (bytes == null) return 'asset:${icon.asset}';
    // Сравниваем содержимое: одно и то же фото, загруженное дважды, — повтор.
    return 'bytes:${bytes.length}:${Object.hashAll(bytes)}';
  }

  /// Картинки, которые стоят больше одного раза на экранах 1–3 (док не
  /// считается): первая из таких иконок → названия экранов, где картинка
  /// стоит. Подпись не важна.
  Map<HomeIcon, List<String>> duplicates() {
    final where = <String, List<String>>{};
    final first = <String, HomeIcon>{};
    final all = screensWithFolderContents;
    for (var g = 0; g < 3; g++) {
      for (final icon in all[g]) {
        final key = imageKey(icon);
        first.putIfAbsent(key, () => icon);
        where.putIfAbsent(key, () => []).add(kIconGroupNames[g]);
      }
    }
    return {
      for (final e in where.entries)
        if (e.value.length > 1) first[e.key]!: e.value,
    };
  }

  /// Иконка [icon] — повтор (её картинка стоит на экранах 1–3 не раз).
  bool isDuplicate(HomeIcon icon, Map<HomeIcon, List<String>> dups) =>
      dups.keys.any((d) => imageKey(d) == imageKey(icon));

  ImageProvider get wallpaperImage => _image(wallpaper, kDefaultWallpaperAsset);
  ImageProvider get photoWidgetImage => _image(photoWidget, kDefaultPhotoWidgetAsset);
  ImageProvider iconImage(HomeIcon icon) => _image(iconImages[icon.id], icon.asset);

  /// Бейджи с учётом стандартных.
  Map<String, int> get effectiveBadges => badges ?? kDefaultBadges;

  /// Число на бейдже иконки (null — бейджа нет). У «Нотаток» бейджа нет.
  /// У папки — сумма бейджей иконок внутри, как в iOS.
  int? badgeFor(HomeIcon icon) {
    if (icon.id == kNotesIconId) return null;
    if (isFolder(icon)) {
      final sum = folderIcons(icon).fold<int>(0, (s, i) => s + (effectiveBadges[i.id] ?? 0));
      return sum > 0 ? sum : null;
    }
    return effectiveBadges[icon.id];
  }

  /// Без нулей и «Нотаток»; совпадает со стандартными — null.
  static Map<String, int>? normalizeBadges(Map<String, int>? map) {
    if (map == null) return null;
    final clean = {
      for (final e in map.entries)
        if (e.value > 0 && e.key != kNotesIconId) e.key: e.value,
    };
    final same = clean.length == kDefaultBadges.length &&
        clean.entries.every((e) => kDefaultBadges[e.key] == e.value);
    return same ? null : clean;
  }
  String iconLabel(HomeIcon icon) => iconLabels[icon.id] ?? icon.label;

  bool get hasCustomWallpaper => wallpaper != null;
  bool get hasCustomPhotoWidget => photoWidget != null;

  /// «Моя» иконка (не стандартная).
  bool isUserIcon(HomeIcon icon) => userIcons.containsKey(icon.id);
  bool isIconImageChanged(HomeIcon icon) => iconImages.containsKey(icon.id);
  bool isIconLabelChanged(HomeIcon icon) => iconLabels.containsKey(icon.id);

  /// Приводит в порядок данные старых версий:
  /// - своя картинка прямо у стандартной иконки → моя иконка с этой
  ///   картинкой (и подписью) на тех же местах; у «Нотаток» картинка
  ///   просто сбрасывается;
  /// - моя иконка без своей картинки (раньше копия делалась и при смене
  ///   подписи) → обратно стандартная, подпись переходит к ней.
  AppearanceData migrateLegacyOverrides() {
    final users = Map.of(userIcons);
    final images = Map.of(iconImages);
    final labels = Map.of(iconLabels);
    final newSlots = Map.of(slots);
    var newPage3 = [for (final id in page3 ?? _defaultPage3) id];
    var changed = false;

    void replace(String from, String? to) {
      for (final group in [kPage1Icons, kPage2Icons, kDockIcons]) {
        for (final slot in group) {
          if ((newSlots[slot.id] ?? slot.id) != from) continue;
          if (to == null || to == slot.id) {
            newSlots.remove(slot.id);
          } else {
            newSlots[slot.id] = to;
          }
        }
      }
      newPage3 = [
        for (final p in newPage3)
          if (p != from) p else if (to != null) to,
      ];
    }

    for (final id in images.keys.where(kIconById.containsKey).toList()) {
      changed = true;
      final image = images.remove(id)!;
      if (id == kNotesIconId) continue;
      final uid = '$userIconPrefix$id';
      users[uid] = id;
      images[uid] = image;
      final label = labels.remove(id);
      if (label != null) labels[uid] = label;
      replace(id, uid);
    }
    for (final uid in users.keys.where((u) => !images.containsKey(u)).toList()) {
      changed = true;
      final baseId = users.remove(uid)!;
      final label = labels.remove(uid);
      final base = baseId.isEmpty ? null : baseId;
      if (base != null && label != null) labels.putIfAbsent(base, () => label);
      replace(uid, base);
    }
    if (!changed) return this;
    return copyWith(userIcons: users, iconImages: images, iconLabels: labels, slots: newSlots, page3: newPage3);
  }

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
  static const String _kUserIcons = 'appearance_user_icons';
  static const String _kIconImages = 'appearance_icon_images';
  static const String _kIconLabels = 'appearance_icon_labels';
  static const String _kSlots = 'appearance_slots';
  static const String _kPage3 = 'appearance_page3';
  static const String _kBadges = 'appearance_badges';
  static const String _kFolders = 'appearance_folders';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // «Мои» иконки: вместо существующей стандартной (не «Нотаток») или
    // загруженные с нуля ('').
    final users = _decodeMap(
      prefs.getString(_kUserIcons),
      (s) => s.isEmpty || (kIconById.containsKey(s) && s != kNotesIconId) ? s : null,
    );
    final folders = _decodeFolders(prefs.getString(_kFolders));
    final allFolders = folders ?? kDefaultFolders;
    value = AppearanceData(
      folders: folders,
      wallpaper: _decodeBytes(prefs.getString(_kWallpaper)),
      photoWidget: _decodeBytes(prefs.getString(_kPhotoWidget)),
      userIcons: users,
      iconImages: _decodeMap(prefs.getString(_kIconImages), _decodeBytes),
      iconLabels: _decodeMap(prefs.getString(_kIconLabels), (s) => s),
      // Неизвестные id пропускаем; «Нотатки» стоят только на третьем экране;
      // папки — не в доке.
      slots: {
        for (final e in _decodeMap(
          prefs.getString(_kSlots),
          (s) => AppearanceData.iconById(s, users, allFolders) != null && s != kNotesIconId ? s : null,
        ).entries)
          if (!(allFolders.containsKey(e.value) && kDockIcons.any((d) => d.id == e.key))) e.key: e.value,
      },
      page3: AppearanceData.normalizePage3(_decodeList(prefs.getString(_kPage3)), users, allFolders),
      badges: _decodeBadges(prefs.getString(_kBadges)),
    ).migrateLegacyOverrides();
  }

  Future<void> save(AppearanceData data) async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> put(String key, String? v) =>
        v == null ? prefs.remove(key) : prefs.setString(key, v);

    await put(_kWallpaper, data.wallpaper == null ? null : base64Encode(data.wallpaper!));
    await put(_kPhotoWidget, data.photoWidget == null ? null : base64Encode(data.photoWidget!));
    await put(_kUserIcons, data.userIcons.isEmpty ? null : jsonEncode(data.userIcons));
    await put(
      _kIconImages,
      data.iconImages.isEmpty ? null : jsonEncode(data.iconImages.map((k, v) => MapEntry(k, base64Encode(v)))),
    );
    await put(_kIconLabels, data.iconLabels.isEmpty ? null : jsonEncode(data.iconLabels));
    await put(_kSlots, data.slots.isEmpty ? null : jsonEncode(data.slots));
    await put(_kPage3, data.page3 == null ? null : jsonEncode(data.page3));
    await put(_kBadges, data.badges == null ? null : jsonEncode(data.badges));
    await put(
      _kFolders,
      data.folders == null
          ? null
          : jsonEncode({
              for (final e in data.folders!.entries) e.key: {'name': e.value.name, 'icons': e.value.icons},
            }),
    );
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

  static Map<String, HomeFolder>? _decodeFolders(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final raw = jsonDecode(json);
      if (raw is! Map) return null;
      return AppearanceData.normalizeFolders({
        for (final e in raw.entries)
          if (e.value is Map && '${e.key}'.startsWith(kFolderPrefix))
            '${e.key}': (
              name: '${(e.value as Map)['name'] ?? 'Папка'}',
              icons: [for (final id in ((e.value as Map)['icons'] as List? ?? const [])) if (id is String) id],
            ),
      });
    } on FormatException {
      return null;
    }
  }

  static Map<String, int>? _decodeBadges(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final raw = jsonDecode(json);
      if (raw is! Map) return null;
      return AppearanceData.normalizeBadges({
        for (final e in raw.entries)
          if (e.value is int) '${e.key}': e.value as int,
      });
    } on FormatException {
      return null;
    }
  }

  static List<String>? _decodeList(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final raw = jsonDecode(json);
      return raw is List ? [for (final e in raw) if (e is String) e] : null;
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
