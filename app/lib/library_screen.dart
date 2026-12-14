import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'main.dart';

/// The signed-in user's PDFs in the private 'docs' bucket.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _bucket = nestcore.storage.from('docs');
  List<Map<String, dynamic>> _files = [];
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
      setState(() {
        _files = items.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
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
    setState(() => _uploading = true);
    try {
      final bytes = await file.xFile.readAsBytes();
      final path = 'user-${user.id}/${file.name}';
      await _bucket.upload(path: path, bytes: bytes, contentType: 'application/pdf', upsert: true);
      debugPrint('uploaded docs/$path (${bytes.length} bytes)');
      await _refresh();
    } catch (e) {
      debugPrint('upload error: $e');
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _nameOf(Map<String, dynamic> f) {
    final n = (f['name'] ?? f['path'] ?? f['key'] ?? '').toString();
    return n.split('/').last;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My PDFs'),
        actions: [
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
            ListTile(
              dense: true,
              title: Text('Signed in as ${nestcore.auth.currentUser?.email ?? ''}'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_files.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No PDFs yet')),
              )
            else
              for (final f in _files)
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: Text(_nameOf(f)),
                  subtitle: Text('${((f['size'] ?? f['metadata']?['size'] ?? 0) as num) ~/ 1024} KB'),
                ),
          ],
        ),
      ),
    );
  }
}
