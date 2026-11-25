import 'dart:convert';
import 'dart:typed_data';

/// Маленькая настоящая PNG-картинка (1×1) для тестов загрузки изображений.
final Uint8List kTestPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Вторая, другая картинка — чтобы отличать замены друг от друга.
final Uint8List kTestPng2 = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);
