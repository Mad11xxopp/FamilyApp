import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalCryptoService {
  LocalCryptoService._();

  static final LocalCryptoService instance = LocalCryptoService._();
  static const _keyPrefsKey = 'local_health_encryption_key_v1';
  static const _prefix = 'enc:v1:';

  Future<String> encryptText(String value) async {
    if (value.isEmpty || isEncrypted(value)) return value;

    final key = await _loadOrCreateKey();
    final nonce = _randomBytes(16);
    final plainBytes = utf8.encode(value);
    final cipherBytes = _xorWithKeyStream(plainBytes, key, nonce);
    final tag = _hmac(key, [...utf8.encode('auth'), ...nonce, ...cipherBytes]);

    return [
      _prefix.substring(0, _prefix.length - 1),
      base64UrlEncode(nonce),
      base64UrlEncode(cipherBytes),
      base64UrlEncode(tag),
    ].join(':');
  }

  Future<String> decryptText(String value) async {
    if (!isEncrypted(value)) return value;

    final parts = value.split(':');
    if (parts.length != 5) return value;

    final key = await _loadOrCreateKey();
    final nonce = base64Url.decode(parts[2]);
    final cipherBytes = base64Url.decode(parts[3]);
    final savedTag = base64Url.decode(parts[4]);
    final actualTag = _hmac(key, [
      ...utf8.encode('auth'),
      ...nonce,
      ...cipherBytes,
    ]);

    if (!_constantTimeEquals(savedTag, actualTag)) {
      throw StateError('Encrypted health record failed integrity check.');
    }

    final plainBytes = _xorWithKeyStream(cipherBytes, key, nonce);
    return utf8.decode(plainBytes);
  }

  bool isEncrypted(String value) => value.startsWith(_prefix);

  Future<Uint8List> _loadOrCreateKey() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyPrefsKey);
    if (existing != null) return base64Url.decode(existing);

    final key = _randomBytes(32);
    await prefs.setString(_keyPrefsKey, base64UrlEncode(key));
    return key;
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  Uint8List _xorWithKeyStream(List<int> input, List<int> key, List<int> nonce) {
    final output = Uint8List(input.length);
    var offset = 0;
    var counter = 0;

    while (offset < input.length) {
      final block = _hmac(key, [
        ...utf8.encode('stream'),
        ...nonce,
        ..._counterBytes(counter),
      ]);
      for (var i = 0; i < block.length && offset < input.length; i++) {
        output[offset] = input[offset] ^ block[i];
        offset++;
      }
      counter++;
    }

    return output;
  }

  Uint8List _hmac(List<int> key, List<int> data) {
    final digest = Hmac(sha256, key).convert(data);
    return Uint8List.fromList(digest.bytes);
  }

  List<int> _counterBytes(int value) => [
    (value >> 24) & 0xff,
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  ];

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
