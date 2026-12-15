// Step 5: collection 'docs' exists and a signed-in user may add documents (userIngest true). Off -> 403.
import { requireConfig, result, signIn, ingestAndWait, USER_A } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const r = await ingestAndWait(a.token, { text: 'Verify step 5: a signed-in user can add this note.', title: 'verify-05' });
if (r.status === 403) result(false, `403: ${r.raw?.message ?? 'forbidden'} -> tick "Let signed-in users add documents" on 'docs'`);
if (r.status === 404) result(false, "no collection 'docs': Studio → Settings → AI → Collections → New collection");
result(r.status < 300 && r.body?.status === 'ready', `a signed-in user's document was accepted and is ${r.body?.status}`);
