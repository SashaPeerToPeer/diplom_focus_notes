// ════════════════════════════════════════════════════════════════════
// ГЛАВНЫЙ ЭКРАН ПО УМОЛЧАНИЮ — правится здесь, руками.
//
// Здесь всё, что стоит на главном экране «из коробки»: обои, фото
// в виджете, иконки каждого экрана и дока (картинка и подпись).
// В приложении («Доп. настройки») можно поставить свои картинки и
// подписи — они хранятся отдельно, а кнопка «Сбросить» возвращает
// к тому, что написано в этом файле.
//
// Как поменять иконку по умолчанию:
//   1. положите картинку в assets/… (папка уже указана в pubspec.yaml);
//   2. поменяйте `asset` и/или `label` в нужной строке ниже.
//
// ⚠ Важно для фокуса (экраны 1 и 2): порядок строк = ячейки сетки 4×6
// слева направо, сверху вниз. Цифры вводятся свайпом с ячеек 13–15,
// 17–19, 21–23 (см. trick_logic.dart), поэтому строки не добавлять и не
// удалять, только менять картинку и подпись. Третий экран — без цифр:
// туда строки можно добавлять (до 24). `id` не менять: по нему хранятся
// картинки, подписи и расстановка, выбранные в приложении.
// ════════════════════════════════════════════════════════════════════

/// Иконка главного экрана.
/// [id] — постоянный ключ (по нему хранятся пользовательские замены),
/// [asset] — картинка по умолчанию, [label] — подпись по умолчанию.
typedef HomeIcon = ({String id, String asset, String label});

/// Обои главного экрана и экрана блокировки.
const String kDefaultWallpaperAsset = 'assets/background/background.jpg';

/// Фото в виджете «Фото» на первом экране.
const String kDefaultPhotoWidgetAsset = 'assets/widgets/photo_widget.jpg';

/// Первый экран: ячейки 0–7 заняты виджетами «Погода» и «Фото» (2×2),
/// иконки начинаются с ячейки 8.
const int kPage1FirstCell = 8;

/// Первый экран, ячейки 8–23 (под виджетами).
const List<HomeIcon> kPage1Icons = [
  // ряд 3 (ячейки 8–11)
  (id: 'p1_facetime', asset: 'assets/images1/facetime.png', label: 'FaceTime'),
  (id: 'p1_itunes', asset: 'assets/images1/itunes.png', label: 'iTunes Store'),
  (id: 'p1_photo', asset: 'assets/images1/photo.png', label: 'Фото'),
  (id: 'p1_mail', asset: 'assets/images1/mail.png', label: 'Пошта'),
  // ряд 4 (ячейки 12–15; 13–15 — цифры 1, 2, 3)
  (id: 'p1_measure', asset: 'assets/images1/measure.png', label: 'Рулетка'),
  (id: 'p1_reminders', asset: 'assets/images1/reminders.png', label: 'Нагадування'),
  (id: 'p1_clock', asset: 'assets/images1/clock.png', label: 'Годинник'),
  (id: 'p1_tv', asset: 'assets/images1/apple-tv.png', label: 'TV'),
  // ряд 5 (ячейки 16–19; 17–19 — цифры 4, 5, 6)
  (id: 'p1_podcasts', asset: 'assets/images1/podcasts.png', label: 'Подкасти'),
  (id: 'p1_appstore', asset: 'assets/images1/app-store.png', label: 'App Store'),
  (id: 'p1_maps', asset: 'assets/images1/apple-map.png', label: 'Карти'),
  (id: 'p1_music', asset: 'assets/images1/apple-music.png', label: 'Музика'),
  // ряд 6 (ячейки 20–23; 21–23 — цифры 7, 8, 9)
  (id: 'p1_wallet', asset: 'assets/images1/wallet.png', label: 'Wallet'),
  (id: 'p1_settings', asset: 'assets/images1/settings.png', label: 'Налаштування'),
  (id: 'p1_authenticator', asset: 'assets/images1/Gooogle_aut.png', label: 'Authenticator'),
  (id: 'p1_health', asset: 'assets/images1/health.png', label: 'Health'),
];

/// Второй экран, ячейки 0–23. Ячейка 9 — цифра 0, 13–15, 17–19, 21–23 — 1–9.
const List<HomeIcon> kPage2Icons = [
  // ряд 1 (ячейки 0–3)
  (id: 'p2_instagram', asset: 'assets/images2/instagram.png', label: 'Instagram'),
  (id: 'p2_vodafone', asset: 'assets/images2/vodafone.png', label: 'My Vodafone'),
  (id: 'p2_binance', asset: 'assets/images2/binance.png', label: 'Binance'),
  (id: 'p2_tiktok', asset: 'assets/images2/tiktok-app-icon.png', label: 'TikTok'),
  // ряд 2 (ячейки 4–7)
  (id: 'p2_zen', asset: 'assets/images2/zen.png', label: 'ZEN.COM'),
  (id: 'p2_bolt', asset: 'assets/images2/Bolt.png', label: 'Bolt'),
  (id: 'p2_discord', asset: 'assets/images2/discord-square-color-icon.png', label: 'Discord'),
  (id: 'p2_oshad', asset: 'assets/images2/oshad.png', label: 'Ощад'),
  // ряд 3 (ячейки 8–11; 9 — цифра 0)
  (id: 'p2_jamboard', asset: 'assets/images2/GJamboard.png', label: 'Jamboard'),
  (id: 'p2_sheets', asset: 'assets/images2/googlesheets.png', label: 'Таблицi'),
  (id: 'p2_reddit', asset: 'assets/images2/reddit.png', label: 'Reddit'),
  (id: 'p2_snapchat', asset: 'assets/images2/snapchat.png', label: 'Snapchat'),
  // ряд 4 (ячейки 12–15; 13–15 — цифры 1, 2, 3)
  (id: 'p2_telegram', asset: 'assets/images2/telega.png', label: 'Telegram'),
  (id: 'p2_diia', asset: 'assets/images2/diya.png', label: 'Дiя'),
  (id: 'p2_word', asset: 'assets/images2/word.png', label: 'Word'),
  (id: 'p2_monobank', asset: 'assets/images2/mono.png', label: 'monobank'),
  // ряд 5 (ячейки 16–19; 17–19 — цифры 4, 5, 6)
  (id: 'p2_privat24', asset: 'assets/images2/privat24.png', label: 'Privat24'),
  (id: 'p2_steam', asset: 'assets/images2/steam.png', label: 'Steam'),
  (id: 'p2_classroom', asset: 'assets/images2/GClassRoom.png', label: 'Classroom'),
  (id: 'p2_viber', asset: 'assets/images2/viber.png', label: 'Viber'),
  // ряд 6 (ячейки 20–23; 21–23 — цифры 7, 8, 9)
  (id: 'p2_zoom', asset: 'assets/images2/zoom (1).png', label: 'Zoom'),
  (id: 'p2_spotify', asset: 'assets/images2/spotyfi.webp', label: 'Spotify'),
  (id: 'p2_1inch', asset: 'assets/images2/1inch.png', label: '1inch'),
  (id: 'p2_novaposhta', asset: 'assets/images2/novaposhta.png', label: 'Нова Пошта'),
];

/// Стандартные иконки третьего экрана. Здесь нет цифр, поэтому в
/// приложении на него можно добавлять иконки и папки и переставлять их
/// как угодно. «Нотатки» (kNotesIconId) обязательно стоят на этом экране —
/// только они открывают заметки, с любого места. Bond, Uber и Uber Eats
/// по умолчанию лежат в папке «Такси» ([kDefaultFolders]).
const List<HomeIcon> kPage3Icons = [
  (id: kNotesIconId, asset: 'assets/images3/notes.png', label: 'Нотатки'),
  (id: 'p3_bond', asset: 'assets/images3/bond.webp', label: 'Bond'),
  (id: 'p3_uber', asset: 'assets/images3/uber.webp', label: 'Uber'),
  (id: 'p3_ubereats', asset: 'assets/images3/uber_eats.webp', label: 'Uber Eats'),
];

/// Папка на экране: название и иконки внутри (id, по порядку).
typedef HomeFolder = ({String name, List<String> icons});

/// Папка «Такси» по умолчанию.
const String kTaxiFolderId = 'f_taxi';

/// Префикс id папок.
const String kFolderPrefix = 'f_';

/// Сколько иконок помещается в папку (одна страница 3×3).
const int kMaxIconsPerFolder = 9;

/// Папки по умолчанию.
const Map<String, HomeFolder> kDefaultFolders = {
  kTaxiFolderId: (name: 'Такси', icons: ['p3_bond', 'p3_uber', 'p3_ubereats']),
};

/// Третий экран по умолчанию по ячейкам: «Нотатки» и папка «Такси».
const List<String> kDefaultPage3 = [kNotesIconId, kTaxiFolderId];

/// Иконка, которая открывает заметки. Стоит только на третьем экране.
const String kNotesIconId = 'p3_notes';

/// Сколько иконок помещается на экран (сетка 4×6).
const int kMaxIconsPerPage = 24;

/// Док. Подписи в доке не показываются (как в iOS), они нужны только
/// в редакторе иконок.
const List<HomeIcon> kDockIcons = [
  (id: 'dock_phone', asset: 'assets/lowbarimages/phone.png', label: 'Телефон'),
  (id: 'dock_safari', asset: 'assets/lowbarimages/safari.png', label: 'Safari'),
  (id: 'dock_messages', asset: 'assets/lowbarimages/ios-message.png', label: 'Сообщения'),
  (id: 'dock_camera', asset: 'assets/lowbarimages/camera.png', label: 'Камера'),
];

/// Красные бейджи с числом на иконках (id иконки → число), как на
/// iPhone, — для правдоподобия. В приложении их можно поменять, убрать или
/// добавить на любую иконку, кроме «Нотаток».
const Map<String, int> kDefaultBadges = {
  'p2_telegram': 882,
  'p1_mail': 10853,
  'dock_messages': 500,
  'p3_ubereats': 1,
};

/// Число на бейдже, как в iOS: до 10 000 — слитно («1861»), дальше —
/// с пробелом между тысячами («10 853», «36 469»).
String formatBadge(int n) {
  final s = '$n';
  if (n < 10000) return s;
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(' ');
    out.write(s[i]);
  }
  return out.toString();
}

/// Все иконки — для редактора и предзагрузки.
const List<List<HomeIcon>> kAllIconGroups = [kPage1Icons, kPage2Icons, kPage3Icons, kDockIcons];

/// Названия групп — для редактора и сообщений об ошибках.
const List<String> kIconGroupNames = ['Экран 1', 'Экран 2', 'Экран 3', 'Док'];

/// Все стандартные иконки по id.
final Map<String, HomeIcon> kIconById = {
  for (final group in kAllIconGroups)
    for (final icon in group) icon.id: icon,
};
