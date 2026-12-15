// Step 7: search returns scored passages with every field; minSimilarity 0.3 drops weak matches.
import { DATA, call, requireConfig, result, signIn, USER_A } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const s = (q, extra = {}) =>
  call('POST', `${DATA}/ai/v1/collections/docs/search`, { token: a.token, body: { query: q, k: 8, ...extra } });
const real = await s('How fast are refunds paid?');
const vague = await s('stuff');
const vague03 = await s('stuff', { minSimilarity: 0.3 });
const top = real.body?.results?.[0];
const fields = !!top && ['score', 'similarity', 'keywordMatch', 'highlight', 'chunk', 'document'].every((k) => k in top);
const n = (r) => r.body?.results?.length ?? -1;
result(
  real.status === 200 && fields && n(vague03) <= n(vague),
  `real query ${n(real)} results (top similarity ${top?.similarity?.toFixed?.(3)}); vague ${n(vague)} -> ${n(vague03)} with minSimilarity 0.3`,
);
