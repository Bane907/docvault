import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

const _iterations = 60000;

String randomSalt([int n = 16]) {
  final r = Random.secure();
  return base64Url.encode(List.generate(n, (_) => r.nextInt(256)));
}

/// PBKDF2-HMAC-SHA256, one 32-byte block. Args: [secret, salt].
String hashSecretSync(List<String> a) {
  final h = Hmac(sha256, utf8.encode(a[0]));
  var u = h.convert([...utf8.encode(a[1]), 0, 0, 0, 1]).bytes;
  final t = List<int>.from(u);
  for (var i = 1; i < _iterations; i++) {
    u = h.convert(u).bytes;
    for (var j = 0; j < t.length; j++) {
      t[j] ^= u[j];
    }
  }
  return base64Url.encode(Uint8List.fromList(t));
}

Future<String> hashSecret(String secret, String salt) => compute(hashSecretSync, [secret, salt]);

bool constEq(String a, String b) {
  if (a.length != b.length) return false;
  var r = 0;
  for (var i = 0; i < a.length; i++) {
    r |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return r == 0;
}

String normalizeCode(String c) => c.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

String newRecoveryCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  final s = List.generate(12, (_) => chars[r.nextInt(chars.length)]).join();
  return '${s.substring(0, 4)}-${s.substring(4, 8)}-${s.substring(8)}';
}
