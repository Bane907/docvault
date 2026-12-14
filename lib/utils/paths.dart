import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// App-private storage root (not visible to other apps, removed on uninstall).
Future<Directory> appRoot() async {
  final b = await getApplicationSupportDirectory();
  final d = Directory('${b.path}/docvault');
  await d.create(recursive: true);
  return d;
}

Future<Directory> userDir(String uid) async {
  final d = Directory('${(await appRoot()).path}/users/$uid');
  await d.create(recursive: true);
  return d;
}

Future<void> writeJsonAtomic(File f, Object data) async {
  final t = File('${f.path}.tmp');
  await t.writeAsString(jsonEncode(data), flush: true);
  await t.rename(f.path);
}
