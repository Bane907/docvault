import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../utils/format.dart';
import '../widgets/doc_widgets.dart';

enum SortKey { name, date, size }

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen(
      {super.key, this.category = DocCategory.all, this.showBack = false, this.initialQuery = ''});
  final DocCategory category;
  final bool showBack;
  final String initialQuery;
  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsState();
}

class _DocumentsState extends ConsumerState<DocumentsScreen> {
  late final TextEditingController _q = TextEditingController(text: widget.initialQuery);
  late DocCategory _cat = widget.category;
  SortKey _sort = SortKey.date;
  bool _asc = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(docsProvider);
    final q = _q.text.trim().toLowerCase();
    final items = (docs.valueOrNull ?? [])
        .where((d) => _cat == DocCategory.all || categoryOf(d.ext) == _cat)
        .where((d) => q.isEmpty || d.name.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) {
        final c = switch (_sort) {
          SortKey.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          SortKey.date => a.uploadedAt.compareTo(b.uploadedAt),
          SortKey.size => a.size.compareTo(b.size),
        };
        return _asc ? c : -c;
      });

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBack,
        title: Text(widget.showBack ? widget.category.label : 'Documents'),
        actions: [
          PopupMenuButton<SortKey>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort',
            onSelected: (k) => setState(() {
              if (_sort == k) {
                _asc = !_asc;
              } else {
                _sort = k;
                _asc = k == SortKey.name;
              }
            }),
            itemBuilder: (_) => [
              for (final (k, l) in [(SortKey.name, 'Name'), (SortKey.date, 'Upload date'), (SortKey.size, 'Size')])
                CheckedPopupMenuItem(
                    value: k, checked: _sort == k, child: Text('$l ${_sort == k ? (_asc ? '↑' : '↓') : ''}')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search by filename',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(_q.clear)),
            ),
          ),
        ),
        if (widget.category == DocCategory.all)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in DocCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c == DocCategory.all ? 'All' : c.label),
                      selected: _cat == c,
                      onSelected: (_) => setState(() => _cat = c),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: docs.when(
            loading: () => const Padding(padding: EdgeInsets.all(16), child: SkeletonList()),
            error: (e, _) => EmptyState(icon: Icons.error_outline, text: 'Could not load documents: ${errText(e)}'),
            data: (_) => items.isEmpty
                ? EmptyState(
                    icon: Icons.folder_open,
                    text: q.isNotEmpty || _cat != DocCategory.all
                        ? 'No documents match your search or filter.'
                        : 'No documents yet. Use Upload to add some.')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: items.length,
                    itemBuilder: (_, i) => DocTile(doc: items[i]),
                  ),
          ),
        ),
      ]),
    );
  }
}
