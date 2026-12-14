import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../models/app_user.dart';
import '../models/doc_item.dart';
import '../providers/providers.dart';
import '../screens/viewer_screen.dart';
import '../utils/format.dart';

void snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String errText(Object e) {
  if (e is AuthException) return e.message;
  if (e is FileSystemException) return 'the stored file is missing or not accessible';
  final s = e.toString();
  return s.length > 90 ? '${s.substring(0, 90)}…' : s;
}

/// Runs [job] behind a progress dialog; shows a message and returns null on failure.
Future<T?> runWithProgress<T>(
    BuildContext c, String title, Future<T> Function(void Function(double)) job) async {
  final p = ValueNotifier<double>(0);
  showDialog<void>(
    context: c,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: ValueListenableBuilder<double>(
          valueListenable: p,
          builder: (_, v, __) => LinearProgressIndicator(value: v == 0 ? null : v),
        ),
      ),
    ),
  );
  try {
    return await job((v) => p.value = v);
  } catch (e) {
    if (c.mounted) snack(c, '$title failed: ${errText(e)}');
    return null;
  } finally {
    if (c.mounted) Navigator.of(c, rootNavigator: true).pop();
    p.dispose();
  }
}

Future<File?> fetchLocal(BuildContext c, WidgetRef ref, DocItem d) async {
  try {
    return await ref.read(docRepoProvider)!.fileOf(d);
  } catch (e) {
    if (c.mounted) snack(c, 'Could not open file: ${errText(e)}');
    return null;
  }
}

void openDoc(BuildContext c, DocItem d) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => ViewerScreen(doc: d)));

Future<void> shareDoc(BuildContext c, WidgetRef ref, DocItem d) async {
  final f = await fetchLocal(c, ref, d);
  if (f != null) await Share.shareXFiles([XFile(f.path, name: d.name)], text: d.name);
}

Future<void> downloadDoc(BuildContext c, WidgetRef ref, DocItem d) async {
  final f = await fetchLocal(c, ref, d);
  if (f == null) return;
  final out = await FilePicker.platform.saveFile(
      dialogTitle: 'Save ${d.name}', fileName: d.name, bytes: await f.readAsBytes());
  if (out != null && c.mounted) snack(c, 'Saved ${d.name}');
}

Future<void> openExternal(BuildContext c, WidgetRef ref, DocItem d) async {
  final f = await fetchLocal(c, ref, d);
  if (f == null) return;
  final r = await OpenFilex.open(f.path);
  if (r.type != ResultType.done && c.mounted) {
    snack(c, 'No installed app can open .${d.ext} files');
  }
}

Future<void> renameDoc(BuildContext c, WidgetRef ref, DocItem d) async {
  final ctl = TextEditingController(text: d.name);
  final v = await showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('Rename'),
      content: TextField(controller: ctl, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Save')),
      ],
    ),
  );
  ctl.dispose();
  if (v == null || v.isEmpty || v == d.name) return;
  if (v.contains(RegExp(r'[\\/]'))) {
    if (c.mounted) snack(c, 'Name cannot contain slashes');
    return;
  }
  final name = extOf(v) == d.ext ? v : '$v.${d.ext}';
  await ref.read(docRepoProvider)?.rename(d.id, name);
}

Future<bool> deleteDoc(BuildContext c, WidgetRef ref, DocItem d) async {
  final ok = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete document?'),
      content: Text('"${d.name}" will be permanently deleted from this device.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true || !c.mounted) return false;
  final r = await runWithProgress<bool>(c, 'Deleting', (_) async {
    await ref.read(docRepoProvider)!.delete(d);
    return true;
  });
  return r == true;
}

void showDetails(BuildContext c, DocItem d) {
  Widget row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(k, style: TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant))),
          Expanded(child: SelectableText(v)),
        ]),
      );
  showModalBottomSheet<void>(
    context: c,
    showDragHandle: true,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          row('Original name', d.originalName),
          row('Current name', d.name),
          row('Extension', d.ext.isEmpty ? '—' : '.${d.ext}'),
          row('Size', '${Fmt.size(d.size)} (${d.size} bytes)'),
          row('Uploaded', Fmt.date(d.uploadedAt)),
          row('Last modified', Fmt.date(d.modifiedAt)),
          row('Storage location', 'On this device (app-private storage)'),
        ]),
      ),
    ),
  );
}

class DocTile extends ConsumerWidget {
  const DocTile({super.key, required this.doc});
  final DocItem doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = categoryOf(doc.ext);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: cat.color.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
            child: Icon(cat.icon, color: cat.color),
          ),
          title: Text(doc.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${doc.ext.toUpperCase()} · ${Fmt.size(doc.size)} · ${Fmt.date(doc.uploadedAt)}'),
          onTap: () => openDoc(context, doc),
          trailing: PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'open':
                  openDoc(context, doc);
                case 'download':
                  downloadDoc(context, ref, doc);
                case 'share':
                  shareDoc(context, ref, doc);
                case 'rename':
                  renameDoc(context, ref, doc);
                case 'delete':
                  deleteDoc(context, ref, doc);
                case 'details':
                  showDetails(context, doc);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'open', child: Text('Open')),
              PopupMenuItem(value: 'download', child: Text('Download')),
              PopupMenuItem(value: 'share', child: Text('Share')),
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'details', child: Text('View details')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ]),
        ),
      );
}

class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key});
  @override
  State<SkeletonList> createState() => _SkeletonState();
}

class _SkeletonState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return FadeTransition(
      opacity: Tween(begin: .4, end: 1.0).animate(_c),
      child: Column(children: [
        for (var i = 0; i < 6; i++)
          Container(
            height: 68,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
          ),
      ]),
    );
  }
}
