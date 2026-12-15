import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

import 'main.dart';

/// Search the 'docs' collection as the signed-in user. Users find the shared
/// documents and their own private ones, never another user's.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  bool _minSim = false;
  bool _busy = false;
  AiCollectionSearch? _res;
  String? _error;

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await nestcore.collections.from('docs').search(q, k: 8, minSimilarity: _minSim ? 0.3 : null);
      debugPrint('search "$q" minSimilarity=${_minSim ? 0.3 : 'none'} -> ${res.results.length} results');
      setState(() => _res = res);
    } on NestCoreException catch (e) {
      setState(() => _error = '${e.statusCode ?? ''} ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _res;
    return Scaffold(
      appBar: AppBar(title: const Text('Search my PDFs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'Search',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _busy ? null : _search),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('minSimilarity 0.3'),
            value: _minSim,
            onChanged: (v) => setState(() => _minSim = v),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (res != null) ...[
            Text('${res.results.length} results${_minSim ? ' (minSimilarity 0.3)' : ''}',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final r in res.results)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r.document.title ?? 'Untitled'} · chunk ${r.chunk.ordinal}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(r.document.sourceRef ?? '', style: Theme.of(context).textTheme.bodySmall),
                      Text('score ${r.score.toStringAsFixed(4)} · similarity ${r.similarity?.toStringAsFixed(3) ?? '—'}'
                          ' · keywordMatch ${r.keywordMatch}',
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                      const SizedBox(height: 6),
                      Text(r.highlight.isNotEmpty ? r.highlight : r.chunk.content, maxLines: 4, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
