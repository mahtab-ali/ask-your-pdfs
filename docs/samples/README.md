# Sample documents

Two files, both public documents. Never your own private files, never anything with personal data.

| File | What it is | Used in |
|---|---|---|
| `handbook.pdf` | A public manual, policy or spec with a real text layer. | Steps 6, 7, 8, 9 — the document that works |
| `scanned.pdf` | The same kind of document with **no text layer**, like a photocopy. | Step 6 — the ingest that is supposed to fail |

`scanned.pdf` must genuinely have no extractable text, because the episode teaches that
Collections read text and do not run OCR: a document with no text fails, and that is the
single most common thing a viewer will hit.

Make it from any public PDF:

    pdftoppm -r 150 -png source.pdf page
    img2pdf page*.png -o scanned.pdf

If poppler/img2pdf are not on the machine:

    magick convert -density 150 source.pdf -strip scanned.pdf

Check it worked — this must print nothing:

    pdftotext scanned.pdf - | tr -d '[:space:]'

Both PDFs are git-ignored; they are inputs, not part of the repo.
