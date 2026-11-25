import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Для чего выбирается картинка — от этого зависят размер и сжатие.
enum PickPurpose { wallpaper, photoWidget, icon }

/// Выбор картинки: байты или `null`, если пользователь передумал.
/// В тестах подменяется заглушкой.
typedef ImagePickFn = Future<Uint8List?> Function(PickPurpose purpose);

/// Выбор из галереи телефона (в браузере — окно выбора файла).
///
/// Картинка сразу уменьшается и сжимается (JPEG) средствами image_picker,
/// чтобы хранилище не разрасталось: обои — до 1440×2560, фото виджета —
/// до 900×900, иконки — до 256×256.
Future<Uint8List?> pickImageFromGallery(PickPurpose purpose) async {
  final (double maxWidth, double maxHeight, int quality) = switch (purpose) {
    PickPurpose.wallpaper => (1440, 2560, 85),
    PickPurpose.photoWidget => (900, 900, 88),
    PickPurpose.icon => (256, 256, 92),
  };
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    imageQuality: quality,
  );
  return file == null ? null : await file.readAsBytes();
}
