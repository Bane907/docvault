import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../models/doc_item.dart';
import '../utils/format.dart';
import '../utils/paths.dart';

class UploadCancelled implements Exception {
  const UploadCancelled();
}

class UploadToken {
  bool cancelled = false;
  void cancel() => cancelled = true;
}

/// Stores each user's files under users/{uid}/files/{docId}/ in app-private storage and the
/// metadata in users/{uid}/index.json. Other users' folders are never touched.
class DocumentRepository {
  DocumentRepository(this.uid);
  final String uid;
  final _ctl = StreamController<List<DocItem>>.broadcast();
  List<DocItem>? _items;
  Future<void> _tail = Future.value();

  Future<T> _sync<T>(Future<T> Function() f) {
    final c = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        c.complete(await f());
      } catch (e, s) {
        c.completeError(e, s);
      }
    });
    return c.future;
  }

  Future<List<DocItem>> _load() async {
    if (_items != null) return _items!;
    final f = File('${(await userDir(uid)).path}/index.json');
    _items = [];
    if (await f.exists()) {
      try {
        final raw = jsonDecode(await f.readAsString()) as List;
        _items = [for (final m in raw) DocItem.fromJson(m as Map<String, dynamic>)];
      } catch (_) {
        await f.rename('${f.path}.corrupt');
      }
    }
    return _items!;
  }

  Future<void> _commit(List<DocItem> l) async {
    await writeJsonAtomic(File('${(await userDir(uid)).path}/index.json'), [for (final d in l) d.toJson()]);
    _items = l;
    if (!_ctl.isClosed) _ctl.add(List.unmodifiable(l));
  }

  Stream<List<DocItem>> watch() async* {
    yield await _load();
    yield* _ctl.stream;
  }

  /// Copies the file byte-for-byte into private storage (no conversion).
  Future<void> upload(File src, String name, int size,
      {required void Function(double) onProgress, required UploadToken token}) async {
    final safe = name.replaceAll(RegExp(r'[\\/]'), '_');
    final id = '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random().nextInt(1 << 20).toRadixString(36)}';
    final base = await userDir(uid);
    final dir = Directory('${base.path}/files/$id');
    await dir.create(recursive: true);
    final dest = File('${dir.path}/$safe');
    final sink = dest.openWrite();
    var done = 0;
    try {
      await for (final chunk in src.openRead()) {
        if (token.cancelled) throw const UploadCancelled();
        sink.add(chunk);
        done += chunk.length;
        onProgress(size == 0 ? 1 : done / size);
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      if (await dir.exists()) await dir.delete(recursive: true);
      rethrow;
    }
    final now = DateTime.now();
    final item = DocItem(
      id: id,
      name: safe,
      originalName: safe,
      ext: extOf(safe),
      size: await dest.length(),
      storagePath: 'files/$id/$safe',
      uploadedAt: now,
      modifiedAt: now,
    );
    await _sync(() async => _commit([item, ...await _load()]));
  }

  Future<void> rename(String id, String name) => _sync(() async {
        final l = [for (final d in await _load()) d.id == id ? d.copyWith(name: name, modifiedAt: DateTime.now()) : d];
        await _commit(l);
      });

  Future<void> delete(DocItem d) => _sync(() async {
        final dir = Directory('${(await userDir(uid)).path}/files/${d.id}');
        if (await dir.exists()) await dir.delete(recursive: true);
        await _commit([for (final x in await _load()) if (x.id != d.id) x]);
      });

  Future<File> fileOf(DocItem d) async {
    final f = File('${(await userDir(uid)).path}/${d.storagePath}');
    if (!await f.exists()) throw FileSystemException('Stored file is missing', f.path);
    return f;
  }

  Future<Uint8List?> avatar() async {
    final f = File('${(await userDir(uid)).path}/avatar.jpg');
    return await f.exists() ? f.readAsBytes() : null;
  }

  Future<void> setAvatar(File src) async {
    await src.copy('${(await userDir(uid)).path}/avatar.jpg');
  }

  void dispose() => _ctl.close();
}
