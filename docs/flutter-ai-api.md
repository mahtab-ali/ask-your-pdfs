# Flutter AI API: Collections and Threads

The Flutter SDK guide doesn't cover the AI API yet, so these notes were **read from the SDK source**:
`lib/src/ai/ai_data.dart` and `lib/src/ai/ai_data_models.dart` in `nestcore_flutter` **1.13.0** (the
version in `app/pubspec.lock`). Only the calls this app uses are listed. If the SDK changes, the source
wins over this page.

```dart
import 'package:nestcore_flutter/nestcore_flutter.dart';

await EnvConfig.initialize();          // reads NESTCORE_URL and NESTCORE_ANON_KEY from app/.env
final nestcore = NestCoreClient.create();
```

All calls run as the signed-in user. Failures throw `AiException` (a `NestCoreException` with `code`,
`message` and `statusCode`), except `run()`, which yields a `ThreadRunError` event instead.

## Collections

```dart
final docs = nestcore.collections.from('docs');
```

### Ingest a PDF from storage

```dart
final doc = await docs.ingest(
  AiDocumentSource.storage(bucket: 'docs', path: 'user-$uid/handbook.pdf'),
  title: 'handbook.pdf',
  metadata: {'file': 'handbook.pdf'},
);
// doc.status == 'queued'
```

| Parameter | Notes |
|---|---|
| `source` | `AiDocumentSource.storage(bucket:, path:)`: PDF, HTML or text, up to 50 MB. Also `.text(...)`, `.url(...)` and `.chunks(...)` |
| `title`, `metadata` | Stored on the document; `metadata` can be used as a search `filter` |
| `wait: true` | Polls until `ready` or `failed` (`timeout` 2 min, `interval` 1 s) instead of returning `queued` |
| `ownerUserId` | Service key only. A signed-in user's documents are already theirs alone |

A signed-in user may ingest only when the collection has `userIngest` on; otherwise `403` (see
[GOTCHAS.md](../GOTCHAS.md)).

### Watch it become ready

```dart
var d = await docs.getDocument(doc.id);   // status: queued | processing | ready | failed
// d.isDone, d.isReady, d.chunkCount, d.error
final done = await docs.waitFor(doc.id);  // or poll until ready/failed; TIMEOUT after 2 min
final page = await docs.listDocuments(status: 'ready', limit: 50);
await docs.remove(doc.id);                // false if it didn't exist or isn't yours
```

### Search

```dart
final res = await docs.search('What are the six Functions?', k: 8, minSimilarity: 0.3);
for (final r in res.results) {
  r.score;          // fused rank score (vector + keyword, reciprocal rank fusion)
  r.similarity;     // cosine similarity of the vector match, or null
  r.keywordMatch;   // true when the keyword search matched too
  r.highlight;      // the best-matching words, wrapped in **
  r.chunk.ordinal;  // chunk number in the document
  r.chunk.content;
  r.document;       // AiSearchDocument: title, sourceRef
}
```

| Parameter | Notes |
|---|---|
| `k` | Results to return |
| `minSimilarity` | Drops results whose vector similarity is below it. `0.3` removed all 8 results for the vague query "stuff" and kept all 8 for a real question |
| `hybrid: false` | Vector only |
| `filter` | Matches documents whose metadata contains it |

## Threads

```dart
final threads = nestcore.ai.threads;

final page = await threads.list(limit: 1);            // newest first
final t = page.threads.isNotEmpty ? page.threads.first : await threads.create(title: 'My PDFs');
final history = await threads.from(t.id).messages();  // oldest first; each has status, error, metadata
```

### Run with the collection attached

```dart
await for (final ev in threads.from(t.id).run(
  input: question,
  system: 'Answer only from the provided passages. Cite them with [1], [2] and so on. '
          "If the passages don't cover the question, say you don't know.",
  collections: ['docs'],
)) {
  switch (ev) {
    case ThreadRunMessage():  // ev.messageId: the assistant message being written
    case ThreadRunCitation(): // ev.citation: index, title, sourceRef, snippet, score, documentId, chunkId
    case ThreadRunDelta():    // ev.text: append to the reply
    case ThreadRunDone():     // ev.usage: model, tokensIn, tokensOut, costUsd
    case ThreadRunError():    // ev.message, ev.code, ev.statusCode
    default:
  }
}
```

- `input` is saved as a user message first.
- `collections` are searched for passages the model cites as `[n]`. Every `ThreadRunCitation` arrives
  **before** the first `ThreadRunDelta`, so the `[n]` markers can be links from the first word.
- The reply is saved as it streams. Cancelling the subscription closes the connection; the saved message
  then ends with `status: error` and `error: The client disconnected.` (see [GOTCHAS.md](../GOTCHAS.md)).
- Other `run` options: `model`, `provider`, `temperature`, `maxTokens`, `memory`, `tools`,
  `maxContextTokens` (default 8000). `runOnce(...)` takes the same options and returns the finished message
  without streaming.

## Where this app uses them

| File | Calls |
|---|---|
| `app/lib/library_screen.dart` | `storage.from('docs').upload / list`, `collections.from('docs').ingest`, `getDocument` |
| `app/lib/search_screen.dart` | `collections.from('docs').search(q, k:, minSimilarity:)` |
| `app/lib/chat_screen.dart` | `ai.threads.list / create`, `from(id).messages()`, `from(id).run(input:, system:, collections:)` |
