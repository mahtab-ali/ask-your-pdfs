import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

import 'main.dart';

const _system = 'Answer only from the provided passages. Cite them with [1], [2] and so on. '
    "If the passages don't cover the question, say you don't know.";

class _Msg {
  _Msg(this.role, this.text, {this.status = 'complete', this.error, List<AiCitation>? citations})
      : citations = citations ?? [];
  final String role;
  String text;
  String status;
  String? error;
  final List<AiCitation> citations;
}

/// One thread per user, run with the 'docs' collection attached; the reply streams in
/// and every [n] marker opens the passage it cites.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  String? _threadId;
  StreamSubscription<ThreadRunEvent>? _run;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _run?.cancel(); // leaving mid-reply closes the stream, and the server stops the run
    super.dispose();
  }

  /// Reuse this user's thread (threads are private to their owner) or create it,
  /// then load the saved messages with their real status.
  Future<void> _open() async {
    try {
      final threads = nestcore.ai.threads;
      final page = await threads.list(limit: 1);
      final id = page.threads.isNotEmpty ? page.threads.first.id : (await threads.create(title: 'My PDFs')).id;
      final saved = await threads.from(id).messages();
      setState(() {
        _threadId = id;
        _msgs
          ..clear()
          ..addAll(saved.where((m) => m.role == 'user' || m.role == 'assistant').map((m) => _Msg(
                m.role,
                m.text,
                status: m.status,
                error: m.error,
                citations: [
                  for (final c in (m.metadata['citations'] as List? ?? const []))
                    if (c is Map) AiCitation.fromJson(Map<String, dynamic>.from(c)),
                ],
              )));
      });
      for (final m in saved.where((m) => m.role == 'assistant' && m.status != 'complete')) {
        debugPrint('saved reply ${m.id}: status=${m.status} error=${m.error} text="${m.text}"');
      }
      _toBottom();
    } on NestCoreException catch (e) {
      setState(() => _error = '${e.statusCode ?? ''} ${e.message}');
    }
  }

  void _send() {
    final q = _input.text.trim();
    final id = _threadId;
    if (q.isEmpty || id == null || _run != null) return;
    _input.clear();
    final reply = _Msg('assistant', '', status: 'streaming');
    setState(() {
      _msgs.add(_Msg('user', q));
      _msgs.add(reply);
    });
    final t0 = DateTime.now();
    String ms() => '+${DateTime.now().difference(t0).inMilliseconds}ms';
    var firstText = true;
    _run = nestcore.ai.threads
        .from(id)
        .run(input: q, system: _system, collections: const ['docs'])
        .listen((ev) {
      switch (ev) {
        case ThreadRunMessage(:final messageId):
          debugPrint('${ms()} event message $messageId');
        case ThreadRunCitation(:final citation):
          debugPrint('${ms()} event citation [${citation.index}] ${citation.title} (score ${citation.score.toStringAsFixed(3)})');
          setState(() => reply.citations.add(citation));
        case ThreadRunDelta(:final text):
          if (firstText) {
            debugPrint('${ms()} event delta — first text, after ${reply.citations.length} citations');
            firstText = false;
          }
          setState(() => reply.text += text);
          _toBottom();
        case ThreadRunDone(:final usage):
          debugPrint('${ms()} event done ${usage.model} in ${usage.tokensIn} out ${usage.tokensOut} \$${usage.costUsd}');
          setState(() => reply.status = 'complete');
        case ThreadRunError(:final message, :final code, :final statusCode):
          debugPrint('${ms()} event error ${statusCode ?? ''} ${code ?? ''} $message');
          setState(() {
            reply.status = 'error';
            reply.error = message;
          });
        default:
          break;
      }
    }, onDone: () => setState(() => _run = null), onError: (Object e) {
      debugPrint('stream error: $e');
      setState(() {
        reply.status = 'error';
        reply.error = e.toString();
        _run = null;
      });
    });
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });

  void _openCitation(AiCitation c) {
    debugPrint('marker tapped [${c.index}] ${c.title}');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => ConstrainedBox(
        // A passage can be longer than the screen: cap the sheet and let it scroll.
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.8),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('[${c.index}] ${c.title ?? 'Untitled'}', style: Theme.of(context).textTheme.titleMedium),
              if (c.sourceRef != null) Text(c.sourceRef!.split('/').last, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              Text(c.snippet),
            ],
          ),
        ),
      ),
    );
  }

  /// Text with every [n] turned into a tappable chip for citation n.
  Widget _replyText(_Msg m) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in RegExp(r'\[(\d+)\]').allMatches(m.text)) {
      spans.add(TextSpan(text: m.text.substring(last, match.start)));
      final n = int.parse(match.group(1)!);
      final cite = m.citations.where((c) => c.index == n).firstOrNull;
      spans.add(cite == null
          ? TextSpan(text: match.group(0))
          : WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ActionChip(
                  label: Text('$n'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => _openCitation(cite),
                ),
              ),
            ));
      last = match.end;
    }
    spans.add(TextSpan(text: m.text.substring(last)));
    return Text.rich(TextSpan(children: spans), style: Theme.of(context).textTheme.bodyLarge);
  }

  Widget _bubble(_Msg m) {
    final mine = m.role == 'user';
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mine) Text(m.text) else _replyText(m),
            if (!mine && m.status == 'streaming')
              const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator()),
            if (!mine && m.status == 'error')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('status: error — ${m.error ?? ''}', style: TextStyle(color: scheme.error)),
              ),
            if (!mine && m.citations.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${m.citations.length} sources', style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ask your PDFs')),
      body: Column(
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              children: [for (final m in _msgs) _bubble(m)],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(hintText: 'Ask about your PDFs', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: const Icon(Icons.send),
                    tooltip: 'Send',
                    onPressed: _threadId == null || _run != null ? null : _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
