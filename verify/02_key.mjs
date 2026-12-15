// Step 2: the provider key lives on the server. Nothing in app/ holds an AI key, and the gateway answers.
import fs from 'node:fs';
import path from 'node:path';
import { ROOT_DIR, DATA, call, requireConfig, result, signIn, USER_A } from './lib.mjs';

const KEY_PATTERNS = [/sk-(proj-)?[A-Za-z0-9_-]{20,}/, /AIza[0-9A-Za-z_-]{30,}/, /sk-ant-[A-Za-z0-9_-]{20,}/];
const hits = [];
(function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (['build', '.dart_tool', '.git', 'node_modules', '.gradle'].includes(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (/\.(dart|env|example|yaml|json|kts|xml|md)$/.test(e.name) || e.name === '.env') {
      const t = fs.readFileSync(p, 'utf8');
      if (KEY_PATTERNS.some((r) => r.test(t))) hits.push(path.relative(ROOT_DIR, p));
    }
  }
})(path.join(ROOT_DIR, 'app'));
if (hits.length) result(false, `an AI provider key pattern was found in: ${hits.join(', ')}`);
requireConfig();
const { token } = await signIn(USER_A);
const r = await call('GET', `${DATA}/ai/v1/models`, { token });
const n = Array.isArray(r.body) ? r.body.length : (r.body?.models?.length ?? r.body?.data?.length ?? 0);
result(
  r.status === 200 && n > 0,
  r.status === 200
    ? `no AI key in app/, the gateway lists ${n} model(s)`
    : `gateway answered ${r.status}: save an OpenAI or Gemini key in Studio → Settings → AI → Providers`,
);
