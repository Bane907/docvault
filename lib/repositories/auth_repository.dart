import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import '../utils/crypto.dart';
import '../utils/paths.dart';

/// Accounts live in accounts.json inside app-private storage. Passwords and recovery codes are
/// stored only as salted PBKDF2-SHA256 hashes. Nothing leaves the device.
class AuthRepository {
  static const _kSession = 'session_uid';

  Future<File> _file() async => File('${(await appRoot()).path}/accounts.json');

  Future<List<Map<String, dynamic>>> _all() async {
    final f = await _file();
    if (!await f.exists()) return [];
    try {
      return (jsonDecode(await f.readAsString()) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<Map<String, dynamic>> l) async => writeJsonAtomic(await _file(), l);

  AppUser _toUser(Map<String, dynamic> m) => AppUser(
        uid: m['uid'] as String,
        displayName: m['name'] as String,
        email: m['email'] as String,
        createdAt: DateTime.parse(m['createdAt'] as String),
      );

  Future<Map<String, dynamic>?> _byEmail(List<Map<String, dynamic>> l, String email) async {
    final e = email.trim().toLowerCase();
    for (final m in l) {
      if (m['email'] == e) return m;
    }
    return null;
  }

  Future<bool> _check(Map<String, dynamic> m, String pw) async =>
      constEq(await hashSecret(pw, m['salt'] as String), m['hash'] as String);

  Future<void> saveSession(String? uid) async {
    final p = await SharedPreferences.getInstance();
    uid == null ? await p.remove(_kSession) : await p.setString(_kSession, uid);
  }

  Future<AppUser?> restore() async {
    final uid = (await SharedPreferences.getInstance()).getString(_kSession);
    if (uid == null) return null;
    for (final m in await _all()) {
      if (m['uid'] == uid) return _toUser(m);
    }
    return null;
  }

  Future<({AppUser user, String code})> register(String name, String email, String pw) async {
    final list = await _all();
    if (await _byEmail(list, email) != null) {
      throw const AuthException('An account with this email already exists on this device.');
    }
    final salt = randomSalt(), rSalt = randomSalt(), code = newRecoveryCode();
    final m = <String, dynamic>{
      'uid': '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random.secure().nextInt(1 << 30).toRadixString(36)}',
      'name': name,
      'email': email.trim().toLowerCase(),
      'createdAt': DateTime.now().toIso8601String(),
      'salt': salt,
      'hash': await hashSecret(pw, salt),
      'rSalt': rSalt,
      'rHash': await hashSecret(normalizeCode(code), rSalt),
    };
    list.add(m);
    await _save(list);
    return (user: _toUser(m), code: code);
  }

  Future<AppUser> login(String email, String pw) async {
    final m = await _byEmail(await _all(), email);
    if (m == null || !await _check(m, pw)) throw const AuthException('Incorrect email or password.');
    return _toUser(m);
  }

  /// Returns a NEW recovery code (the old one stops working).
  Future<String> resetPassword(String email, String code, String newPw) async {
    final list = await _all();
    final m = await _byEmail(list, email);
    final ok = m != null &&
        constEq(await hashSecret(normalizeCode(code), m['rSalt'] as String), m['rHash'] as String);
    if (!ok) throw const AuthException('Email or recovery code is incorrect.');
    final salt = randomSalt(), rSalt = randomSalt(), next = newRecoveryCode();
    m['salt'] = salt;
    m['hash'] = await hashSecret(newPw, salt);
    m['rSalt'] = rSalt;
    m['rHash'] = await hashSecret(normalizeCode(next), rSalt);
    await _save(list);
    return next;
  }

  Future<Map<String, dynamic>> _verified(List<Map<String, dynamic>> l, String uid, String pw) async {
    final m = l.where((x) => x['uid'] == uid).firstOrNull;
    if (m == null || !await _check(m, pw)) throw const AuthException('Incorrect password.');
    return m;
  }

  Future<void> changePassword(String uid, String current, String next) async {
    final list = await _all();
    final m = await _verified(list, uid, current);
    final salt = randomSalt();
    m['salt'] = salt;
    m['hash'] = await hashSecret(next, salt);
    await _save(list);
  }

  Future<AppUser> updateName(String uid, String name) async {
    final list = await _all();
    final m = list.firstWhere((x) => x['uid'] == uid);
    m['name'] = name;
    await _save(list);
    return _toUser(m);
  }

  /// Deletes the account and every document, from this device.
  Future<void> deleteAccount(String uid, String pw) async {
    final list = await _all();
    await _verified(list, uid, pw);
    list.removeWhere((x) => x['uid'] == uid);
    await _save(list);
    final d = await userDir(uid);
    if (await d.exists()) await d.delete(recursive: true);
    await saveSession(null);
  }

  static String message(Object e) =>
      e is AuthException ? e.message : 'Something went wrong. Please try again.';
}
