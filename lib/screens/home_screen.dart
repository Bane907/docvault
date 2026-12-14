import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';
import 'documents_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final user = ref.watch(authStateProvider).valueOrNull;
    final docs = ref.watch(docsProvider);
    final used = ref.watch(storageUsedProvider);
    final list = docs.valueOrNull ?? [];
    final first = (user?.displayName ?? '').split(' ').first;

    void openCategory(DocCategory c, [String q = '']) => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => DocumentsScreen(category: c, showBack: true, initialQuery: q)));

    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Welcome${first.isEmpty ? '' : ', $first'} 👋',
            style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SearchBar(
          hintText: 'Search documents',
          leading: const Icon(Icons.search),
          elevation: const WidgetStatePropertyAll(0),
          onSubmitted: (q) => openCategory(DocCategory.all, q),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _Stat(icon: Icons.description_outlined, label: 'Documents', value: '${list.length}')),
          const SizedBox(width: 12),
          Expanded(child: _Stat(icon: Icons.storage_rounded, label: 'Storage used', value: Fmt.size(used))),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => ref.read(tabProvider.notifier).state = 2,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: const Text('Upload document'),
        ),
        const SizedBox(height: 24),
        Text('Categories', style: t.textTheme.titleMedium),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            for (final c in DocCategory.values)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => openCategory(c),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Icon(c.icon, color: c.color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${c == DocCategory.all ? list.length : list.where((d) => categoryOf(d.ext) == c).length} files',
                              style: t.textTheme.bodySmall),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Recently uploaded', style: t.textTheme.titleMedium),
        const SizedBox(height: 12),
        if (docs.isLoading && list.isEmpty)
          const SkeletonList()
        else if (list.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: EmptyState(icon: Icons.folder_open, text: 'No documents yet. Upload your first file.'))
        else
          for (final d in list.take(5)) DocTile(doc: d),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 8),
            Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      );
}
