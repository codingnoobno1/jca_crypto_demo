import 'dart:typed_data';

abstract class DigestImpl {
  Future<Uint8List> digest(Uint8List data);
}

abstract class HmacImpl {
  Future<Uint8List> sign(Uint8List data);
}

abstract class AesGcmImpl {
  Future<Uint8List> encrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128});
  Future<Uint8List> decrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128});
}

abstract class KeyGenImpl {
  Future<Uint8List> generateKey(int bits);
}

