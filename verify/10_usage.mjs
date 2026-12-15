// Step 10: every finished reply records its model, tokens and cost on the message.
import { DATA, call, requireConfig, result, signIn, USER_A } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const list = await call('GET', `${DATA}/ai/v1/threads?limit=20`, { token: a.token });
const threads = list.body?.threads ?? (Array.isArray(list.body) ? list.body : []);
for (const th of threads) {
  const m = await call('GET', `${DATA}/ai/v1/threads/${th.id}/messages`, { token: a.token });
  const done = (Array.isArray(m.body) ? m.body : []).find((x) => x.role === 'assistant' && x.status === 'complete');
  if (done) {
    result(
      !!done.model && done.tokens_out > 0 && done.cost_usd != null,
      `reply by ${done.model}: ${done.tokens_in} in / ${done.tokens_out} out, $${done.cost_usd}`,
    );
  }
}
result(false, 'no finished reply yet: run npm run verify:08 first');
