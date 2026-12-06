import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Parent PIN hashing (salted SHA-256). The PIN itself is never stored.
class PinService {
  static bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

  static String newSalt() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String hash(String pin, String salt) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < 2000; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64Url.encode(digest);
  }

  static bool verify(String pin, String salt, String expectedHash) =>
      expectedHash.isNotEmpty && hash(pin, salt) == expectedHash;
}
