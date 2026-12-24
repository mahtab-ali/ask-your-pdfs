# Ask Your PDFs

A Flutter app on [Nestcore](https://nestcore.io) that answers questions from **your own PDFs** and
cites the passage behind every answer. Tap a `[n]` marker and you see the exact text it came from.

Built step by step on camera in [episode 5 of the Nestcore series](https://youtu.be/A35Yianri9o). Every prompt sent to the agent is in
[`prompts/`](prompts/), every step has a git tag to check out, and every step has a script that tells you
PASS or FAIL against **your own** project.

<p align="center">
  <img src="docs/images/hero-citation.png" alt="The app with citation [2] open, showing the passage from handbook.pdf" width="300">
  &nbsp;&nbsp;
  <img src="docs/images/marker-tap.gif" alt="Tapping a [2] marker opens the cited passage" width="300">
</p>

## Follow along

| Step | Video | Prompt | Checkpoint | Verify | At the end of the step you should see |
|---|---|---|---|---|---|
| 01 How "chat with your PDF" works | [1:18](https://youtu.be/A35Yianri9o?t=78) | none (diagram) | none | none | The idea: PDF → chunks → vectors → the closest passages go to the model, which cites them |
| 02 Put the key on the server | [2:12](https://youtu.be/A35Yianri9o?t=132) | none (Studio: Settings → AI → Providers) | `git checkout step-02-key` | `npm run verify:02` | No AI key anywhere in `app/`; the app holds only the project URL and anon key |
| 03 Sign-in, and the Test Mode trap | [3:21](https://youtu.be/A35Yianri9o?t=201) | [03-auth.md](prompts/03-auth.md) | `git checkout step-03-auth` | `npm run verify:03` | Email code sign-in on one screen; the session survives a restart |
| 04 Make every upload private | [4:23](https://youtu.be/A35Yianri9o?t=263) | [04-storage.md](prompts/04-storage.md) | `git checkout step-04-storage` | `npm run verify:04` | A private `docs` bucket; each user sees only their own `user-<uid>/` files |
| 05 The collection | [5:05](https://youtu.be/A35Yianri9o?t=305) | [05-collection.md](prompts/05-collection.md) | `git checkout step-05-collection` | `npm run verify:05` | Collection `docs` (400 / 60) with **Let signed-in users add documents** ticked |
| 06 Feed it a PDF | [5:57](https://youtu.be/A35Yianri9o?t=357) | [06-ingest.md](prompts/06-ingest.md) | `git checkout step-06-ingest` | `npm run verify:06` | `handbook.pdf` goes queued → processing → ready; a scanned PDF goes to failed |
| 07 Search it before you chat | [7:16](https://youtu.be/A35Yianri9o?t=436) | [06b-search.md](prompts/06b-search.md) | `git checkout step-07-search` | `npm run verify:07` | Scored passages with similarity, keyword match and highlight; `minSimilarity 0.3` drops the junk |
| 08 Make it cite its sources | [8:16](https://youtu.be/A35Yianri9o?t=496) | [07-thread.md](prompts/07-thread.md) | `git checkout step-08-thread` | `npm run verify:08` | Citations arrive before the first word; every `[n]` opens its passage |
| 09 Break it on purpose | [9:28](https://youtu.be/A35Yianri9o?t=568) | [08-tests.md](prompts/08-tests.md) | `git checkout step-09-tests` | `npm run verify:09` | A second user finds none of the first user's documents |
| 10 What it cost, and shipping it | [10:56](https://youtu.be/A35Yianri9o?t=656) | none (Studio: Usage, Traces, Branches) | `git checkout step-10-usage` | `npm run verify:10` | Every reply carries its model, tokens and cost; the promotion preview, not applied |

Things that went wrong on camera, with the exact messages, are in [GOTCHAS.md](GOTCHAS.md).

## How it works

![PDF to chunks to vectors](docs/images/chunks-to-vectors.png)

1. The user uploads a PDF to a **private** storage bucket (`docs`, path `user-<uid>/<file>`).
2. The app asks the collection `docs` to **ingest** it from storage. Nestcore reads the text, cuts it into
   ~400-token chunks with 60 tokens of overlap, and embeds each chunk. Collections read text; they do not
   run OCR.
3. A question runs on a **thread** with `collections: ['docs']`. Nestcore searches the user's own chunks,
   sends the closest passages to the model with the question, and streams back the citations first, then
   the answer with `[n]` markers.
4. The AI provider key stays on the server. The app only ever holds the project URL and the anon key.

The Flutter calls the app uses are written up in [docs/flutter-ai-api.md](docs/flutter-ai-api.md).

## Run it yourself

You need Flutter 3.x, Node 18 or newer, and an Android emulator or phone.

1. **Create a free Nestcore project** at [nestcore.io](https://nestcore.io). Work on its **Development** branch.
2. **Save an AI key on the server:** Studio → Settings → AI → Providers. Use a **Gemini or OpenAI** key
   (an Anthropic key can't make embeddings, and the collection needs them).
3. **Connect your coding agent** to the project. Episode 2 shows how:
   [Why I Let an AI Run My Backend](https://youtu.be/4WZlt2xhkm8).
4. **Create the backend** (or send the prompts in `prompts/` to your agent, in order):
   - a private storage bucket `docs` ([backend/storage.md](backend/storage.md))
   - a collection `docs` with **Let signed-in users add documents** ticked
     ([backend/collection.md](backend/collection.md))
   - for testing, turn on **Test Mode** (Studio → Settings → General): every email code is `1234` and no
     email is sent. Turn it off before real users arrive.
5. **Configure the app:**

   ```sh
   cd app
   cp .env.example .env    # then fill in your project URL and anon key
   flutter pub get
   flutter run
   ```

6. **Add a PDF** with a real text layer (a public manual or policy works well), wait for **ready**, then tap
   **Ask**.

## Verify scripts

`verify/NN_*.mjs` checks one step against your own project and prints `PASS` or `FAIL` with one line of why.
There are no hard-coded IDs. The scripts read `NESTCORE_URL` and `NESTCORE_ANON_KEY` from the environment, or
from `app/.env`, and sign in two throwaway users (`verify-a@pdf-demo.app`, `verify-b@pdf-demo.app`) with Test
Mode's code `1234` (set `TEST_CODE` to override).

```sh
npm run verify:02    # ... through verify:10
```

| Script | Checks |
|---|---|
| `02_key` | No AI provider key pattern in `app/`, and the project answers |
| `03_auth` | Email-code sign-in returns a session |
| `04_storage` | A's upload is visible to A, invisible to B, and has no public URL |
| `05_collection` | A signed-in user may add a document to `docs` (403 means `userIngest` is off) |
| `06_ingest` | A PDF uploaded to storage is ingested and becomes `ready` |
| `07_search` | Search returns scored passages with every field; `minSimilarity` filters weak ones |
| `08_thread` | A thread run with `docs` attached returns citations and `[n]` markers |
| `09_tests` | User B finds none of A's private documents, in search or in citations |
| `10_usage` | Finished replies record model, tokens and cost |

## Repo layout

```
app/        Flutter app (lib/: sign-in, library, search, chat)
backend/    what was created on the backend, and how to recreate it
prompts/    every prompt sent to the agent, word for word
verify/     one PASS/FAIL script per step
docs/       the Flutter AI API notes, README images, sample-PDF notes
GOTCHAS.md  the real failures from the recording, with exact messages
```

## Episodes

- Episode 2, connect the agent: [youtu.be/4WZlt2xhkm8](https://youtu.be/4WZlt2xhkm8)
- Episode 5, this build: [youtu.be/A35Yianri9o](https://youtu.be/A35Yianri9o)

## License

[MIT](LICENSE)
