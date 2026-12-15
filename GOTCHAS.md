# Gotchas

Everything below happened for real while this app was built on camera. The messages are copied exactly
from the recording. None of them were retried until they looked good.

## 1. A scanned PDF fails to ingest (step 6)

A PDF that is only pictures of pages (a photocopy or a phone scan) has no text layer. Collections read
text; they do not run OCR. The document goes `queued` → `failed` and its `error` is:

```
The document has no text to index.
```

**Fix:** run OCR first (for example `ocrmypdf scanned.pdf out.pdf`), or export the PDF again from the
original document. To check a PDF before you upload it, this should print some text:

```sh
pdftotext your.pdf - | head
```

## 2. A user's ingest is refused with 403 (step 5)

With **Let signed-in users add documents** (`userIngest`) off, a signed-in user can upload the file to
storage, but `collections.from('docs').ingest(...)` is refused:

```
403 FORBIDDEN Collection "docs" takes documents from the service key only (set userIngest to let users add their own).
```

**Fix:** Studio → Settings → AI → Collections → `docs` → tick **Let signed-in users add documents**. Each
user's documents are then readable by that user alone.

## 3. No 429 for email codes while Test Mode is on (step 3)

The project limits email codes to **3 requests per hour** per address, and the plan was to show the
`429` you get on the fourth. It never came. With **Test Mode** on, the same address asked for a code six
times in a row and got HTTP 200 every time:

```json
{"success":true,"message":"Debug mode is enabled for this project — no email was sent. Use the configured debug verification code.","email":"aisha@pdf-demo.app","expires_in":600}
```

Test Mode skips the code limit as well as the email. That is handy while you build, and it means **you
can't test your rate-limit handling with Test Mode on**. Turn it off (Studio → Settings → General) before
you test that, and before real users arrive: while it is on, every code is `1234`.

## 4. An interrupted reply is saved as an error, with the partial text (step 9)

Close the app while an answer is still streaming, then open it again. The message is not lost and not
marked complete. It comes back from `threads.from(id).messages()` with:

```
status: error
error:  The client disconnected.
```

and the text that had streamed so far (in the recording, 4,918 characters ending mid-sentence).

Two more things to know:

- **The server keeps going for a while.** The trace for that reply shows `status error`,
  `This operation was aborted` after **15,076 ms**, with 1,207 output tokens: the model kept generating for
  about 12 seconds after the app died, and those tokens were billed.
- **Show the status.** If your UI only renders `content`, a half answer looks like a whole one. This app
  prints `status: error — <error>` under any reply that isn't `complete`.

## 5. A 7.7 MB PDF upload got a 413 (step 6)

Not planned. An 18-page scan at 150 dpi (7.67 MB) was refused by storage before it reached the
collection:

```
StorageException(HTTP_ERROR) 413 Request Entity Too Large
```

The body was a plain web-server error page, not a Nestcore JSON error. The storage docs say 50 MB per
file; at the time of recording the upload endpoint refused this one. A 0.9 MB PDF and a 0.5 MB scan went
through. If you hit this, make the file smaller (fewer pages, lower dpi, greyscale) and say so in your
UI instead of showing the raw error.

## 6. With no passages, the model can still answer, with fake markers (step 9)

User B has no documents. B's search found **0 results** and the run sent **0 citations**: none of
user A's passages leaked. But asked "What are the six Functions of the Cybersecurity Framework?", the
model answered anyway from its own knowledge, and wrote `[1][2]` markers that point at nothing.

Privacy held; grounding didn't. The system prompt says to answer only from the passages, and that isn't
enough on its own. If an answer must be grounded, check in the app: when a run brings no
`ThreadRunCitation` events, show "Nothing in your PDFs covers this" instead of the model's text, and don't
turn `[n]` into a link unless citation `n` arrived.

With passages present, the same instruction did work: asked about the yearly cost of cyber insurance,
which the handbook doesn't cover, the model said:

> The provided passages do not contain information about the yearly cost of cyber insurance for a small
> business. Therefore, I do not know the answer.
