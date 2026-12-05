import 'dart:math';

final Random _random = Random();

/// Creates a unique text id such as "m3k2x9a1b2c3".
String generateId() {
  final String time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final String noise = _random.nextInt(1 << 30).toRadixString(36);
  return '$time$noise';
}
