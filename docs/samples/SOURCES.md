# Sample sources

| File | Source | Licence |
|---|---|---|
| `handbook.pdf` | NIST SP 1300, *NIST Cybersecurity Framework 2.0: Small Business Quick-Start Guide* (Feb 2024, 9 pages), downloaded 2026-12-14 from https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.1300.pdf (DOI https://doi.org/10.6028/NIST.SP.1300) | US federal government work, public domain in the US |
| `scanned.pdf` | The same file, rasterised to remove the text layer: `pdftoppm -r 150 -png handbook.pdf page` then `img2pdf page*.png -o scanned.pdf` (poppler 26.09.0 via scoop, img2pdf 0.6.3 via pip) | Same |

Check: `pdftotext handbook.pdf - | wc -c` = 18865; `pdftotext scanned.pdf - | wc -c` = 9 (nine page-break characters, 0 non-whitespace; `pdffonts` lists no fonts).

Why this document: about 5,000 tokens of text, so roughly 12-14 chunks at the 400-token default — enough for search ranking in step 7, and well inside the Free plan's 50,000 embedding tokens a month even with several re-takes.
