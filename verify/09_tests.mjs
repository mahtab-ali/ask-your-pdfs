// Step 9: user B finds none of user A's private documents, in search or as citations.
import { DATA, call, requireConfig, result, signIn, USER_A, USER_B } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const b = await signIn(USER_B);
const isA = (ref, title) => String(ref ?? '').includes(a.user.id) || String(title ?? '').startsWith('verify-');
const s = await call('POST', `${DATA}/ai/v1/collections/docs/search`, {
  token: b.token,
  body: { query: 'How fast are refunds paid?', k: 8 },
});
const leaked = (s.body?.results ?? []).filter((x) => isA(x.document?.sourceRef, x.document?.title));
const t = await call('POST', `${DATA}/ai/v1/threads`, { token: b.token, body: { title: 'verify-09' } });
const r = await call('POST', `${DATA}/ai/v1/threads/${t.body.id}/run`, {
  token: b.token,
  body: { input: 'How fast are refunds paid?', collections: ['docs'], stream: false },
});
const cited = (r.body?.citations ?? []).filter((c) => isA(c.sourceRef, c.title));
result(
  s.status === 200 && leaked.length === 0 && cited.length === 0,
  `B's search returned ${leaked.length} of A's passages; B's answer cites ${cited.length} of them`,
);
