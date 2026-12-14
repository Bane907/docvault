import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import '../models/doc_item.dart';
import '../repositories/auth_repository.dart';
import '../repositories/document_repository.dart';

final authRepoProvider = Provider<AuthRepository>((ref) => AuthRepository());

class SessionNotifier extends StateNotifier<AsyncValue<AppUser?>> {
  SessionNotifier(this._repo) : super(const AsyncValue.loading()) {
    _init();
  }
  final AuthRepository _repo;

  Future<void> _init() async {
    try {
      state = AsyncValue.data(await _repo.restore());
    } catch (e, s) {
      state = AsyncValue.error(e, s);
    }
  }

  Future<void> setUser(AppUser? u) async {
    await _repo.saveSession(u?.uid);
    state = AsyncValue.data(u);
  }

  Future<void> login(String email, String pw) async => setUser(await _repo.login(email, pw));
  Future<void> logout() => setUser(null);
  Future<void> updateName(String name) async {
    final u = state.valueOrNull;
    if (u != null) state = AsyncValue.data(await _repo.updateName(u.uid, name));
  }
}

final authStateProvider = StateNotifierProvider<SessionNotifier, AsyncValue<AppUser?>>(
    (ref) => SessionNotifier(ref.watch(authRepoProvider)));
final uidProvider = Provider<String?>((ref) => ref.watch(authStateProvider).valueOrNull?.uid);

final docRepoProvider = Provider<DocumentRepository?>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return null;
  final repo = DocumentRepository(uid);
  ref.onDispose(repo.dispose);
  return repo;
});

final docsProvider = StreamProvider<List<DocItem>>((ref) {
  final repo = ref.watch(docRepoProvider);
  return repo == null ? const Stream.empty() : repo.watch();
});

final storageUsedProvider = Provider<int>(
    (ref) => (ref.watch(docsProvider).valueOrNull ?? []).fold(0, (a, d) => a + d.size));

final avatarProvider =
    FutureProvider.autoDispose<Uint8List?>((ref) async => ref.watch(docRepoProvider)?.avatar());

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
final tabProvider = StateProvider<int>((ref) => 0);

Future<void> saveTheme(ThemeMode m) async =>
    (await SharedPreferences.getInstance()).setString('theme', m.name);

Future<ThemeMode> loadTheme() async {
  final s = (await SharedPreferences.getInstance()).getString('theme');
  return ThemeMode.values.firstWhere((m) => m.name == s, orElse: () => ThemeMode.system);
}
