// Step 6: a PDF uploaded to storage is ingested from storage and becomes ready.
import { requireConfig, result, signIn, textPdf, upload, ingestAndWait, USER_A } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const path = `user-${a.user.id}/verify-handbook.pdf`;
const up = await upload(a.token, path, textPdf('Refunds are paid within 14 days to the original card.'));
if (up.status >= 300) result(false, `upload: ${up.status}`);
const r = await ingestAndWait(a.token, { storage: { bucket: 'docs', path }, title: 'verify-handbook.pdf' });
if (r.status >= 300) result(false, `ingest: ${r.status} ${r.raw?.message ?? ''}`);
result(r.body.status === 'ready', `storage PDF -> ${r.body.status}${r.body.error ? `: ${r.body.error}` : ''}`);
