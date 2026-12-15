// Step 8: a thread run with 'docs' attached returns citations and an answer that uses [n] markers.
import { DATA, call, requireConfig, result, signIn, USER_A } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const t = await call('POST', `${DATA}/ai/v1/threads`, { token: a.token, body: { title: 'verify-08' } });
if (t.status >= 300) result(false, `create thread: ${t.status}`);
const r = await call('POST', `${DATA}/ai/v1/threads/${t.body.id}/run`, {
  token: a.token,
  body: {
    input: 'How fast are refunds paid?',
    collections: ['docs'],
    stream: false,
    system: "Answer only from the provided passages, cite them with [1], [2], and say you don't know if they don't cover it.",
  },
});
const cites = r.body?.citations?.length ?? 0;
result(
  r.status === 200 && cites > 0 && /\[\d+\]/.test(r.body?.text ?? ''),
  `${cites} citation(s); answer: ${(r.body?.text ?? `HTTP ${r.status}`).slice(0, 120)}`,
);
