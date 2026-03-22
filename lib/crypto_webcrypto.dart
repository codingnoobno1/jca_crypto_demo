import 'dart:typed_data';
import 'package:webcrypto/webcrypto.dart';
import 'impl_interface.dart';

class WebCryptoDigestImpl implements DigestImpl {
  final Hash hash;
  WebCryptoDigestImpl(this.hash);

  @override
  Future<Uint8List> digest(Uint8List data) async {
    return await hash.digestBytes(data);
  }
}

class WebCryptoHmacImpl implements HmacImpl {
  final Uint8List key;
  final Hash hash;

  WebCryptoHmacImpl(this.key, this.hash);

  @override
  Future<Uint8List> sign(Uint8List data) async {
    final hmacKey = await HmacSecretKey.importRawKey(key, hash);
    return await hmacKey.signBytes(data);
  }
}

class WebCryptoAesGcmImpl implements AesGcmImpl {
  final Uint8List key;

  WebCryptoAesGcmImpl(this.key);

  @override
  Future<Uint8List> encrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128}) async {
    final aesKey = await AesGcmSecretKey.importRawKey(key);
    return await aesKey.encryptBytes(data, iv, additionalData: additionalData, tagLength: tagLength);
  }

  @override
  Future<Uint8List> decrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128}) async {
    final aesKey = await AesGcmSecretKey.importRawKey(key);
    return await aesKey.decryptBytes(data, iv, additionalData: additionalData, tagLength: tagLength);
  }
}

class CryptoWebCrypto {

  Future<Uint8List> digest(Uint8List data, {String algorithm = 'SHA-256'}) async {
    final hash = algorithm == 'SHA-256' ? Hash.sha256 : Hash.sha512;
    return await WebCryptoDigestImpl(hash).digest(data);
  }

  Future<Uint8List> hmac(Uint8List key, Uint8List data, {String algorithm = 'SHA-256'}) async {
    final hash = algorithm == 'SHA-256' ? Hash.sha256 : Hash.sha512;
    return await WebCryptoHmacImpl(key, hash).sign(data);
  }

  Future<Uint8List> aesGcmEncrypt(Uint8List key, Uint8List iv, Uint8List data) async {
    return await WebCryptoAesGcmImpl(key).encrypt(data, iv);
  }

  Future<Uint8List> aesGcmDecrypt(Uint8List key, Uint8List iv, Uint8List encryptedData) async {
    return await WebCryptoAesGcmImpl(key).decrypt(encryptedData, iv);
  }
}


