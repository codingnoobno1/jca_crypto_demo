import 'dart:typed_data';
import 'dart:math';

Uint8List generateData(int size) {
  final data = Uint8List(size);
  final random = Random(42);
  for (int i = 0; i < size; i++) {
    data[i] = random.nextInt(256);
  }
  return data;
}
