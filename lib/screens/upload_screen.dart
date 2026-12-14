import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../providers/providers.dart';
import '../repositories/document_repository.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';

enum JobState { queued, uploading, done, failed, cancelled, skipped, rejected }

class UploadJob {
  UploadJob(this.file, this.name, this.size);
  final File file;
  final String name;
  final int size;
  JobState state = JobState.queued;
  double progress = 0;
  String? error;
  UploadToken token = UploadToken();
}

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key});
  @override
  ConsumerState<UploadScreen> createState() => _UploadState();
}

class _UploadState extends ConsumerState<UploadScreen> {
  final List<UploadJob> jobs = [];
  bool _running = false;

  Future<void> _pickFiles() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.any);
    if (r == null) return;
    _enqueue([for (final f in r.files) if (f.path != null) (f.path!, f.name, f.size)]);
  }

  Future<void> _pickGallery() async {
    try {
      final xs = await ImagePicker().pickMultiImage();
      if (xs.isEmpty) return;
      _enqueue([for (final x in xs) (x.path, x.name, File(x.path).lengthSync())]);
    } catch (e) {
      if (mounted) snack(context, 'Could not open gallery: ${errText(e)}');
    }
  }

  Future<void> _camera() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92);
      if (x == null) return;
      final name = 'Scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      _enqueue([(x.path, name, File(x.path).lengthSync())]);
    } catch (e) {
      if (mounted) snack(context, 'Camera unavailable: ${errText(e)}');
    }
  }

  void _enqueue(List<(String, String, int)> items) {
    final existing = ref.read(docsProvider).valueOrNull ?? [];
    setState(() {
      for (final (path, name, size) in items) {
        final j = UploadJob(File(path), name, size);
        final err = validateFile(name, size);
        if (err != null) {
          j.state = JobState.rejected;
          j.error = err;
        } else if (existing.any((d) => (d.name == name || d.originalName == name) && d.size == size) ||
            jobs.any((o) =>
                o.name == name &&
                o.size == size &&
                (o.state == JobState.queued || o.state == JobState.uploading || o.state == JobState.done))) {
          j.state = JobState.skipped;
          j.error = 'Duplicate — this file is already in your library';
        }
        jobs.insert(0, j);
      }
    });
    _pump();
  }

  Future<void> _pump() async {
    if (_running) return;
    _running = true;
    try {
      while (mounted) {
        final next = jobs.reversed.where((j) => j.state == JobState.queued).firstOrNull;
        if (next == null) break;
        await _run(next);
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _run(UploadJob j) async {
    setState(() => j.state = JobState.uploading);
    try {
      await ref.read(docRepoProvider)!.upload(j.file, j.name, j.size, token: j.token, onProgress: (p) {
        if (mounted) setState(() => j.progress = p);
      });
      j.state = JobState.done;
    } on UploadCancelled {
      j.state = JobState.cancelled;
    } catch (e) {
      j.state = JobState.failed;
      j.error = errText(e);
    }
    if (mounted) setState(() {});
  }

  void _retry(UploadJob j) {
    setState(() {
      j.state = JobState.queued;
      j.progress = 0;
      j.error = null;
      j.token = UploadToken();
    });
    _pump();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Upload')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          for (final (icon, label, fn) in [
            (Icons.upload_file, 'Files', _pickFiles),
            (Icons.photo_library_outlined, 'Gallery', _pickGallery),
            (Icons.photo_camera_outlined, 'Camera', _camera),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: fn,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(children: [
                        Icon(icon, size: 30, color: t.colorScheme.primary),
                        const SizedBox(height: 8),
                        Text(label),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text(
            'Files are stored exactly as selected. Max 100 MB each. '
            'Camera captures a photo and uploads it as a JPG.',
            style: t.textTheme.bodySmall),
        const SizedBox(height: 16),
        if (jobs.isEmpty)
          const Padding(
              padding: EdgeInsets.only(top: 48),
              child: EmptyState(icon: Icons.cloud_upload_outlined, text: 'Choose files to upload.'))
        else
          for (final j in jobs) _JobTile(job: j, onCancel: () => setState(j.token.cancel), onRetry: () => _retry(j)),
      ]),
    );
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job, required this.onCancel, required this.onRetry});
  final UploadJob job;
  final VoidCallback onCancel, onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (String label, Color color) = switch (job.state) {
      JobState.queued => ('Waiting…', cs.onSurfaceVariant),
      JobState.uploading => ('Uploading ${(job.progress * 100).round()}%', cs.primary),
      JobState.done => ('Uploaded', Colors.green),
      JobState.failed => ('Failed: ${job.error}', cs.error),
      JobState.cancelled => ('Cancelled', cs.onSurfaceVariant),
      JobState.skipped => (job.error ?? 'Skipped', Colors.orange),
      JobState.rejected => (job.error ?? 'Rejected', cs.error),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(job.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(Fmt.size(job.size), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                if (job.state == JobState.uploading) LinearProgressIndicator(value: job.progress == 0 ? null : job.progress),
                Text(label, style: TextStyle(color: color, fontSize: 12)),
              ]),
            ),
            if (job.state == JobState.uploading || job.state == JobState.queued)
              IconButton(icon: const Icon(Icons.close), tooltip: 'Cancel', onPressed: onCancel),
            if (job.state == JobState.failed || job.state == JobState.cancelled)
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Retry', onPressed: onRetry),
            if (job.state == JobState.done) const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.check_circle, color: Colors.green)),
          ]),
        ),
      ),
    );
  }
}
