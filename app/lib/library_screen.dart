import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

import 'chat_screen.dart';
import 'main.dart';
import 'search_screen.dart';

/// The signed-in user's PDFs in the private 'docs' bucket, each with its
/// status in the 'docs' collection: queued, processing, ready or failed.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _bucket = nestcore.storage.from('docs');
  final _collection = nestcore.collections.from('docs');
  List<Map<String, dynamic>> _files = [];

  /// Collection documents by storage path (the document's title is the file name).
  final Map<String, AiDocument> _docs = {};

  /// Ingest calls the server refused (e.g. 403 when userIngest is off), by path.
  final Map<String, String> _ingestErrors = {};
  bool _loading = true;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Lists the whole bucket on purpose: it is private, so the server returns
  /// only the files this user uploaded. Another user's files never come back.
  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final items = await _bucket.list();
      final page = await _collection.listDocuments(limit: 100);
      setState(() {
        _files = items.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        for (final d in page.documents.reversed) {
          final key = _keyFor(d);
          if (key != null) _docs[key] = d;
        }
        _error = null;
      });
    } catch (e) {
      debugPrint('list error: $e');
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUpload() async {
    final user = nestcore.auth.currentUser;
    if (user == null) return; // uploads need the user's session, never the anon key alone
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (picked.isEmpty) return;
    final file = picked.first;
    final path = 'user-${user.id}/${file.name}';
    setState(() => _uploading = true);
    try {
      final bytes = await file.xFile.readAsBytes();
      await _bucket.upload(path: path, bytes: bytes, contentType: 'application/pdf', upsert: true);
      debugPrint('uploaded docs/$path (${bytes.length} bytes)');
      await _refresh();
    } catch (e) {
      debugPrint('upload error: $e');
      setState(() => _error = e.toString());
      return;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
    await _ingest(path, file.name);
  }

  /// Hand the stored file to the collection, then poll until it is ready or failed.
  Future<void> _ingest(String path, String name) async {
    setState(() {
      _ingestErrors.remove(path);
      _docs.remove(path);
    });
    try {
      var doc = await _collection.ingest(
        AiDocumentSource.storage(bucket: 'docs', path: path),
        title: name,
        metadata: {'path': path},
      );
      _show(path, doc);
      while (!doc.isDone && mounted) {
        await Future<void>.delayed(const Duration(seconds: 1));
        doc = await _collection.getDocument(doc.id);
        _show(path, doc);
      }
    } on NestCoreException catch (e) {
      final msg = '${e.statusCode ?? ''} ${e.code ?? ''} ${e.message}'.trim();
      debugPrint('ingest refused: $msg');
      setState(() => _ingestErrors[path] = msg);
    }
  }

  void _show(String path, AiDocument doc) {
    final prev = _docs[path];
    if (prev?.status != doc.status) {
      debugPrint('ingest ${doc.title}: ${doc.status}'
          '${doc.isReady ? ' (${doc.chunkCount} chunks)' : ''}'
          '${doc.error != null ? ' — ${doc.error}' : ''}');
    }
    if (mounted) setState(() => _docs[path] = doc);
  }

  String? _keyFor(AiDocument d) {
    final p = d.metadata['path'];
    if (p is String) return p;
    final ref = d.sourceRef;
    if (ref == null) return null;
    return ref.startsWith('docs/') ? ref.substring(5) : ref;
  }

  String _pathOf(Map<String, dynamic> f) => (f['path'] ?? f['name'] ?? f['key'] ?? '').toString();

  Widget _status(String path) {
    final scheme = Theme.of(context).colorScheme;
    final refused = _ingestErrors[path];
    if (refused != null) {
      return Text('ingest refused: $refused', style: TextStyle(color: scheme.error));
    }
    final doc = _docs[path];
    if (doc == null) return const Text('not in the collection yet');
    return switch (doc.status) {
      'ready' => Text('ready · ${doc.chunkCount} chunks', style: TextStyle(color: Colors.green.shade700)),
      'failed' => Text('failed: ${doc.error ?? 'unknown error'}', style: TextStyle(color: scheme.error)),
      _ => Row(children: [
          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          Text(doc.status),
        ]),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My PDFs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Ask',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Sign out', onPressed: () => nestcore.auth.signOut()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _pickAndUpload,
        icon: _uploading
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.upload_file),
        label: Text(_uploading ? 'Uploading…' : 'Add a PDF'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            ListTile(dense: true, title: Text('Signed in as ${nestcore.auth.currentUser?.email ?? ''}')),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_loading && _files.isEmpty)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_files.isEmpty)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No PDFs yet')))
            else
              for (final f in _files)
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(_pathOf(f).split('/').last),
                  subtitle: _status(_pathOf(f)),
                ),
          ],
        ),
      ),
    );
  }
}
