import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../providers/providers.dart';
import '../repositories/auth_repository.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';
import 'settings_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _pickAvatar(BuildContext c, WidgetRef ref) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, imageQuality: 85);
    if (x == null || !c.mounted) return;
    final ok = await runWithProgress<bool>(c, 'Uploading photo', (_) async {
      await ref.read(docRepoProvider)!.setAvatar(File(x.path));
      return true;
    });
    if (ok == true) ref.invalidate(avatarProvider);
  }

  Future<void> _editName(BuildContext c, WidgetRef ref, String current) async {
    final ctl = TextEditingController(text: current);
    final v = await showDialog<String>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(controller: ctl, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctl.dispose();
    if (v == null || v.length < 2 || v == current || !c.mounted) return;
    try {
      await ref.read(authStateProvider.notifier).updateName(v);
    } catch (e) {
      if (c.mounted) snack(c, AuthRepository.message(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final user = ref.watch(authStateProvider).valueOrNull;
    final avatar = ref.watch(avatarProvider).valueOrNull;
    final used = ref.watch(storageUsedProvider);
    final count = ref.watch(docsProvider).valueOrNull?.length ?? 0;
    final name = user?.displayName ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: Stack(children: [
            CircleAvatar(
              radius: 52,
              backgroundColor: t.colorScheme.primaryContainer,
              backgroundImage: avatar != null ? MemoryImage(avatar) : null,
              child: avatar == null
                  ? Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: TextStyle(fontSize: 40, color: t.colorScheme.onPrimaryContainer))
                  : null,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: IconButton.filled(
                  iconSize: 18, icon: const Icon(Icons.edit), onPressed: () => _pickAvatar(context, ref)),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text(name, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
        Center(child: Text(user?.email ?? '', style: t.textTheme.bodyMedium)),
        const SizedBox(height: 20),
        Card(
          child: Column(children: [
            ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Full name'),
                subtitle: Text(name.isEmpty ? '—' : name),
                trailing: const Icon(Icons.edit_outlined, size: 18),
                onTap: () => _editName(context, ref, name)),
            ListTile(
                leading: const Icon(Icons.event_outlined),
                title: const Text('Member since'),
                subtitle: Text(Fmt.date(user?.createdAt))),
            ListTile(
                leading: const Icon(Icons.storage_outlined),
                title: const Text('Storage used'),
                subtitle: Text('${Fmt.size(used)} across $count documents')),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ),
      ]),
    );
  }
}
