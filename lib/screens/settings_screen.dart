import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../repositories/auth_repository.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';

const _privacy = 'DocVault stores everything on this device only: your account, your documents and their details '
    'are kept in the app\'s private storage and are never uploaded to any server. Passwords and recovery codes are '
    'stored only as salted hashes. Each account has its own separate library. Deleting a document or your account '
    'removes it from this device permanently. Uninstalling the app or clearing its data deletes all documents, and '
    'there is no cloud backup, so keep copies of important files elsewhere.';
const _terms = 'You are responsible for the files you upload and must have the right to store them. '
    'Do not upload unlawful content. The service is provided "as is"; keep your own backups of important files.';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _info(BuildContext c, String title, String body) => showDialog<void>(
        context: c,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(body)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );

  Future<void> _changePassword(BuildContext c, WidgetRef ref) async {
    final cur = TextEditingController(), next = TextEditingController();
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Form(
          key: key,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
                controller: cur,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Current password'),
                validator: (v) => (v ?? '').isEmpty ? 'Required' : null),
            const SizedBox(height: 12),
            TextFormField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
                validator: validatePassword),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Update')),
        ],
      ),
    );
    final (a, b) = (cur.text, next.text);
    cur.dispose();
    next.dispose();
    if (ok != true || !c.mounted) return;
    try {
      await ref.read(authRepoProvider).changePassword(ref.read(uidProvider)!, a, b);
      if (c.mounted) snack(c, 'Password updated');
    } catch (e) {
      if (c.mounted) snack(c, AuthRepository.message(e));
    }
  }

  Future<void> _deleteAccount(BuildContext c, WidgetRef ref) async {
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('This permanently deletes your account and ALL your documents. This cannot be undone.'),
          const SizedBox(height: 12),
          TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm password')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete everything')),
        ],
      ),
    );
    final password = pw.text;
    pw.dispose();
    if (ok != true || !c.mounted) return;
    final uid = ref.read(uidProvider)!;
    final auth = ref.read(authRepoProvider);
    final done = await runWithProgress<bool>(c, 'Deleting account', (_) async {
      await auth.deleteAccount(uid, password); // checks the password first
      return true;
    });
    if (done == true) {
      ref.read(tabProvider.notifier).state = 0;
      if (c.mounted) Navigator.of(c).popUntil((r) => r.isFirst);
      await ref.read(authStateProvider.notifier).setUser(null);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Theme'),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
            ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
          ],
          selected: {mode},
          onSelectionChanged: (s) {
            ref.read(themeModeProvider.notifier).state = s.first;
            saveTheme(s.first);
          },
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(children: [
            ListTile(leading: const Icon(Icons.lock_reset), title: const Text('Change password'), onTap: () => _changePassword(context, ref)),
            ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy policy'), onTap: () => _info(context, 'Privacy policy', _privacy)),
            ListTile(leading: const Icon(Icons.gavel_outlined), title: const Text('Terms and conditions'), onTap: () => _info(context, 'Terms and conditions', _terms)),
            ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About DocVault'),
                onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'DocVault',
                    applicationVersion: '1.0.0',
                    applicationIcon: const Icon(Icons.folder_special_rounded, size: 40),
                    children: const [Text('Personal document manager.')])),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Log out?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log out')),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
                ref.read(tabProvider.notifier).state = 0;
                Navigator.of(context).popUntil((r) => r.isFirst);
                await ref.read(authStateProvider.notifier).logout();
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
              title: Text('Manage account: delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => _deleteAccount(context, ref),
            ),
          ]),
        ),
      ]),
    );
  }
}
