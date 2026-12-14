import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

import '../models/doc_item.dart';
import '../providers/providers.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';

class ViewerScreen extends ConsumerStatefulWidget {
  const ViewerScreen({super.key, required this.doc});
  final DocItem doc;
  @override
  ConsumerState<ViewerScreen> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<ViewerScreen> {
  File? _file;
  double _p = 0;
  Object? _err;
  PdfControllerPinch? _pdf;
  String? _text;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _err = null;
      _p = 0;
    });
    try {
      final f = await ref.read(docRepoProvider)!.fileOf(widget.doc);
      final ext = widget.doc.ext;
      if (ext == 'pdf') {
        _pdf = PdfControllerPinch(document: PdfDocument.openFile(f.path));
      } else if (kTextExt.contains(ext)) {
        final len = await f.length();
        final bytes = await f.openRead(0, 1000000).expand((x) => x).toList();
        _text = utf8.decode(bytes, allowMalformed: true) +
            (len > 1000000 ? '\n\n… preview truncated (first 1 MB). Download for the full file.' : '');
      }
      if (mounted) setState(() => _file = f);
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doc;
    return Scaffold(
      appBar: AppBar(
        title: Text(d.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(icon: const Icon(Icons.share), tooltip: 'Share', onPressed: () => shareDoc(context, ref, d)),
          IconButton(icon: const Icon(Icons.download), tooltip: 'Download', onPressed: () => downloadDoc(context, ref, d)),
          IconButton(icon: const Icon(Icons.open_in_new), tooltip: 'Open with…', onPressed: () => openExternal(context, ref, d)),
          IconButton(icon: const Icon(Icons.info_outline), tooltip: 'Details', onPressed: () => showDetails(context, d)),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final d = widget.doc;
    if (_err != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text('Could not load this document: ${errText(_err!)}', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ]),
        ),
      );
    }
    if (_file == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 160, child: LinearProgressIndicator(value: _p == 0 ? null : _p)),
          const SizedBox(height: 12),
          const Text('Loading document…'),
        ]),
      );
    }
    if (d.ext == 'pdf' && _pdf != null) {
      return Column(children: [
        Expanded(child: PdfViewPinch(controller: _pdf!)),
        PdfPageNumber(
          controller: _pdf!,
          builder: (_, state, page, count) => Padding(
            padding: const EdgeInsets.all(8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: page > 1
                      ? () => _pdf!.previousPage(curve: Curves.ease, duration: const Duration(milliseconds: 250))
                      : null),
              Text('$page / ${count ?? '–'}'),
              IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: (count != null && page < count)
                      ? () => _pdf!.nextPage(curve: Curves.ease, duration: const Duration(milliseconds: 250))
                      : null),
            ]),
          ),
        ),
      ]);
    }
    if (kImageExt.contains(d.ext) && d.ext != 'heic') {
      return InteractiveViewer(
        minScale: .5,
        maxScale: 6,
        child: Center(
          child: Image.file(_file!,
              errorBuilder: (_, __, ___) => const Text('This image could not be decoded.')),
        ),
      );
    }
    if (_text != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(_text!, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
      );
    }
    final cat = categoryOf(d.ext);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(cat.icon, size: 64, color: cat.color),
          const SizedBox(height: 16),
          Text(d.name, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
              'DocVault cannot preview .${d.ext} files inside the app. '
              'Open it in another app, or download / share the original file.',
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          FilledButton.icon(
              onPressed: () => openExternal(context, ref, d),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open with…')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
              onPressed: () => downloadDoc(context, ref, d),
              icon: const Icon(Icons.download),
              label: const Text('Download')),
        ]),
      ),
    );
  }
}
