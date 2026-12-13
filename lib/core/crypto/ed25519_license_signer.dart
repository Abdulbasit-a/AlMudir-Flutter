import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import '../models/models.dart';

class ValidatedKeyResult {
  final Uint8List seed;
  final String fingerprint;
  const ValidatedKeyResult(this.seed, this.fingerprint);
}

class Ed25519LicenseSigner {
  static final Ed25519 _ed25519 = Ed25519();

  static Uint8List parsePrivateSeed(Uint8List rawBytes) {
    if (rawBytes.length == 32) return rawBytes;
    if (rawBytes.length == 64) return Uint8List.sublistView(rawBytes, 0, 32);

    // Check if PEM text
    final asText = utf8.decode(rawBytes, allowMalformed: true).trim();
    Uint8List derBytes = rawBytes;
    if (asText.contains('BEGIN PRIVATE KEY') || asText.contains('BEGIN ED25519 PRIVATE KEY')) {
      final b64 = asText
          .replaceAll(RegExp(r'-----BEGIN [^-]+-----'), '')
          .replaceAll(RegExp(r'-----END [^-]+-----'), '')
          .replaceAll(RegExp(r'\s+'), '');
      derBytes = base64Decode(b64);
    }

    // Standard PKCS#8 Ed25519 private key is 48 bytes (16-byte header + 32-byte seed)
    if (derBytes.length == 48 &&
        derBytes[0] == 0x30 &&
        derBytes[1] == 0x2E &&
        derBytes[14] == 0x04 &&
        derBytes[15] == 0x20) {
      return Uint8List.sublistView(derBytes, 16, 48);
    }
    if (derBytes.length >= 34 && derBytes[derBytes.length - 34] == 0x04 && derBytes[derBytes.length - 33] == 0x20) {
      return Uint8List.sublistView(derBytes, derBytes.length - 32);
    }
    if (derBytes.length == 32) return derBytes;

    throw const FormatException('تنسيق المفتاح الخاص غير مدعوم. تأكد من اختيار مفتاح Ed25519 صالح.');
  }

  static Future<ValidatedKeyResult> validateKeyBytes(Uint8List rawBytes) async {
    final seed = parsePrivateSeed(rawBytes);
    final keyPair = await _ed25519.newKeyPairFromSeed(seed);
    final pubKey = await keyPair.extractPublicKey();
    final digest = await Sha256().hash(pubKey.bytes);
    final fp = digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    return ValidatedKeyResult(seed, fp);
  }

  static Future<String> signWithSeed(LicenseData data, Uint8List seed) async {
    final plan = PlanCatalog.findByCode(data.planCode);
    final isLifetime = plan?.isLifetime ?? false;

    final int? expiresEpochSec;
    final String expiresDisplay;
    if (isLifetime) {
      expiresEpochSec = null;
      expiresDisplay = '';
    } else if (data.expiresAtExactEpochSec != null) {
      expiresEpochSec = data.expiresAtExactEpochSec;
      expiresDisplay = data.expiresDisplayOverride ?? (data.expiresOnDateStr ?? '');
    } else if (data.expiresOnDateStr != null && data.expiresOnDateStr!.isNotEmpty) {
      final d = DateTime.parse(data.expiresOnDateStr!);
      final endOfDayUtc = DateTime.utc(d.year, d.month, d.day, 23, 59, 59);
      expiresEpochSec = endOfDayUtc.millisecondsSinceEpoch ~/ 1000;
      expiresDisplay = data.expiresDisplayOverride ?? data.expiresOnDateStr!;
    } else {
      expiresEpochSec = null;
      expiresDisplay = '';
    }

    final payloadMap = <String, dynamic>{
      'v': 2,
      'c': data.workshopName,
      'm': data.hwid,
      'i': data.issuedDateStr,
      't': data.issuedAtEpochSec,
      'n': data.licenseId,
      'p': data.planCode,
      if (expiresEpochSec != null) 'x': expiresEpochSec,
      'e': expiresDisplay,
    };

    final payloadBytes = utf8.encode(jsonEncode(payloadMap));
    final keyPair = await _ed25519.newKeyPairFromSeed(seed);
    final signature = await _ed25519.sign(payloadBytes, keyPair: keyPair);

    final payloadB64 = _base64UrlNoPad(payloadBytes);
    final sigB64 = _base64UrlNoPad(signature.bytes);
    return '$payloadB64.$sigB64';
  }

  static String generateLicenseId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(8, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join();
  }

  static String _base64UrlNoPad(List<int> bytes) {
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
