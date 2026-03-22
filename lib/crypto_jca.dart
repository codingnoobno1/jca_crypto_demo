import 'dart:typed_data';
import 'package:jni/jni.dart';
import 'jni_bindings.dart';
import 'impl_interface.dart';

class JcaDigestImpl implements DigestImpl {
  final String algorithm;
  JcaDigestImpl(this.algorithm);

  @override
  Future<Uint8List> digest(Uint8List data) async {
    final jArray = JByteArray.from(data);
    JByteArray? result;

    if (algorithm == 'SHA-256') {
      result = Hashing.sha256(jArray);
    } else if (algorithm == 'SHA-512') {
      result = Hashing.sha512(jArray);
    } else {
      throw UnsupportedError("Algorithm $algorithm not supported by JCA.");
    }

    final bytes = Uint8List.fromList(result!.toList());
    jArray.release();
    result.release();
    return bytes;
  }
}

class JcaHmacImpl implements HmacImpl {
  final Uint8List key;
  final String algorithm;

  JcaHmacImpl(this.key, {this.algorithm = 'SHA-256'});

  @override
  Future<Uint8List> sign(Uint8List data) async {
    final jKey = JByteArray.from(key);
    final jData = JByteArray.from(data);
    JByteArray? result;

    if (algorithm == 'SHA-256') {
      result = Hmac.hmacSha256(jKey, jData);
    } else {
      throw UnsupportedError("HMAC Algorithm $algorithm not supported by JCA.");
    }

    final bytes = Uint8List.fromList(result!.toList());
    jKey.release();
    jData.release();
    result.release();
    return bytes;
  }
}

class JcaAesGcmImpl implements AesGcmImpl {
  final Uint8List key;

  JcaAesGcmImpl(this.key);

  @override
  Future<Uint8List> encrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128}) async {
    final jKey = JByteArray.from(key);
    final jIv = JByteArray.from(iv);
    final jData = JByteArray.from(data);

    final result = AesGcm.encrypt(jKey, jIv, jData);
    final bytes = Uint8List.fromList(result!.toList());

    jKey.release();
    jIv.release();
    jData.release();
    result.release();
    return bytes;
  }

  @override
  Future<Uint8List> decrypt(Uint8List data, Uint8List iv, {Uint8List? additionalData, int tagLength = 128}) async {
    final jKey = JByteArray.from(key);
    final jIv = JByteArray.from(iv);
    final jData = JByteArray.from(data);

    final result = AesGcm.decrypt(jKey, jIv, jData);
    final bytes = Uint8List.fromList(result!.toList());

    jKey.release();
    jIv.release();
    jData.release();
    result.release();
    return bytes;
  }
}

class JcaKeyGenImpl implements KeyGenImpl {
  @override
  Future<Uint8List> generateKey(int bits) async {
    final result = AesGcm.generateKey(bits);
    final bytes = Uint8List.fromList(result!.toList());
    result.release();
    return bytes;
  }
}

class CryptoJCA {
  Future<Uint8List> digest(Uint8List data, {String algorithm = 'SHA-256'}) async {
    return await JcaDigestImpl(algorithm).digest(data);
  }

  Future<Uint8List> hmac(Uint8List key, Uint8List data, {String algorithm = 'SHA-256'}) async {
    return await JcaHmacImpl(key, algorithm: algorithm).sign(data);
  }

  Future<Uint8List> aesGcmEncrypt(Uint8List key, Uint8List iv, Uint8List data) async {
    return await JcaAesGcmImpl(key).encrypt(data, iv);
  }

  Future<Uint8List> aesGcmDecrypt(Uint8List key, Uint8List iv, Uint8List encryptedData) async {
    return await JcaAesGcmImpl(key).decrypt(encryptedData, iv);
  }

  Future<Uint8List> generateKey(int bits) async {
    return await JcaKeyGenImpl().generateKey(bits);
  }
}


