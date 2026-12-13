import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class BackupCrypto {
  static const int _iterations = 100000;
  static const int _saltLen = 16;
  static const int _ivLen = 12;

  static Future<String> encryptWithPassphrase(Uint8List plainBytes, String passphrase) async {
    final rng = Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(_saltLen, (_) => rng.nextInt(256)));
    final iv = Uint8List.fromList(List<int>.generate(_ivLen, (_) => rng.nextInt(256)));

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    );
    final derivedKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );

    final aesGcm = AesGcm.with256bits();
    final secretBox = await aesGcm.encrypt(
      plainBytes,
      secretKey: derivedKey,
      nonce: iv,
    );

    final bundle = <String, dynamic>{
      'v': 1,
      'salt': base64Encode(salt),
      'iv': base64Encode(iv),
      'ct': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };
    return jsonEncode(bundle);
  }

  static Future<Uint8List> decryptWithPassphrase(String bundleStr, String passphrase) async {
    final map = jsonDecode(bundleStr) as Map<String, dynamic>;
    final salt = base64Decode(map['salt'] as String);
    final iv = base64Decode(map['iv'] as String);
    final ct = base64Decode(map['ct'] as String);
    final mac = base64Decode(map['mac'] as String);

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    );
    final derivedKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );

    final aesGcm = AesGcm.with256bits();
    final clearBytes = await aesGcm.decrypt(
      SecretBox(ct, nonce: iv, mac: Mac(mac)),
      secretKey: derivedKey,
    );
    return Uint8List.fromList(clearBytes);
  }
}
