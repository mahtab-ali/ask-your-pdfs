// Shared helpers for the verify scripts. No dependencies (Node 18+).
// Config comes from the environment, or from app/.env (the same two lines the app uses):
//   NESTCORE_URL       https://api.nestcore.io/api/project/<your-slug>
//   NESTCORE_ANON_KEY  the project's anon key (public, RLS-protected)
// The scripts never print either value.
// Sign-ins use Test Mode (Studio → Settings → General): every email code is 1234 (override with TEST_CODE).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function readDotEnv() {
  const file = path.join(ROOT, 'app', '.env');
  if (!fs.existsSync(file)) return {};
  const out = {};
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
    if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return out;
}

const env = { ...readDotEnv(), ...process.env };
const KEY = env.NESTCORE_ANON_KEY;

function slugFrom() {
  const url = env.NESTCORE_URL || '';
  const m = url.match(/\/api\/project\/([^/]+)/);
  if (m) return m[1];
  try {
    return JSON.parse(Buffer.from(KEY.split('.')[1], 'base64url').toString()).project_slug;
  } catch {
    return null;
  }
}

export const SLUG = slugFrom();
const API = 'https://api.nestcore.io';
export const DATA = `${API}/api/project/${SLUG}`;
const AUTH = `${API}/api/projects/${SLUG}/auth`;
export const CODE = env.TEST_CODE || '1234';
export const ROOT_DIR = ROOT;

export function result(pass, why) {
  console.log(`${pass ? 'PASS' : 'FAIL'}: ${why}`);
  process.exit(pass ? 0 : 1);
}

export function requireConfig() {
  if (!KEY || !SLUG) result(false, 'set NESTCORE_URL and NESTCORE_ANON_KEY (or create app/.env from app/.env.example)');
}

const unwrap = (b) => (b && typeof b === 'object' && 'data' in b && !('results' in b) && !('documents' in b) ? b.data : b);

export async function call(method, url, { token, body, form } = {}) {
  const headers = {};
  if (KEY) headers.apikey = KEY;
  if (token) headers.authorization = `Bearer ${token}`;
  if (body !== undefined) headers['content-type'] = 'application/json';
  const res = await fetch(url, { method, headers, body: form ?? (body !== undefined ? JSON.stringify(body) : undefined) });
  const text = await res.text();
  let json;
  try { json = JSON.parse(text); } catch { json = text; }
  return { status: res.status, body: unwrap(json), raw: json };
}

/** Sign up (or sign in, if the address exists) with Test Mode's fixed code. Returns { token, user }. */
export async function signIn(email) {
  let r = await call('POST', `${AUTH}/signup-with-email`, { body: { email } });
  if (r.status < 300) {
    r = await call('POST', `${AUTH}/verify-signup`, { body: { email, code: CODE } });
  }
  if (r.status >= 300) {
    const s = await call('POST', `${AUTH}/signin-with-email`, { body: { email } });
    if (s.status >= 300) throw new Error(`sign-in code request: ${s.status} ${JSON.stringify(s.raw).slice(0, 200)}`);
    r = await call('POST', `${AUTH}/verify-signin`, { body: { email, code: CODE } });
  }
  const sess = r.raw?.data?.session || r.raw?.session || r.raw?.data || r.raw;
  if (!sess?.access_token) throw new Error(`verify: ${r.status} ${JSON.stringify(r.raw).slice(0, 200)} (is Test Mode on?)`);
  return { token: sess.access_token, user: sess.user };
}

/** Two stable test users per run of the suite (override with VERIFY_A / VERIFY_B). */
export const USER_A = env.VERIFY_A || 'verify-a@pdf-demo.app';
export const USER_B = env.VERIFY_B || 'verify-b@pdf-demo.app';

/** A one-page PDF with real text, built in memory. */
export function textPdf(line) {
  const content = `BT /F1 14 Tf 72 720 Td (${line.replace(/[()\\]/g, '')}) Tj ET`;
  const objs = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
    `<< /Length ${content.length} >>\nstream\n${content}\nendstream`,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  let pdf = '%PDF-1.4\n';
  const offsets = [];
  objs.forEach((o, i) => { offsets.push(pdf.length); pdf += `${i + 1} 0 obj\n${o}\nendobj\n`; });
  const xref = pdf.length;
  pdf += `xref\n0 ${objs.length + 1}\n0000000000 65535 f \n${offsets.map((o) => `${String(o).padStart(10, '0')} 00000 n \n`).join('')}`;
  pdf += `trailer\n<< /Size ${objs.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  return Buffer.from(pdf, 'latin1');
}

export async function upload(token, filePath, bytes) {
  const form = new FormData();
  form.append('file', new Blob([bytes], { type: 'application/pdf' }), filePath.split('/').pop());
  form.append('path', filePath);
  form.append('upsert', 'true');
  return call('POST', `${DATA}/storage/docs/upload`, { token, form });
}

export async function ingestAndWait(token, body, timeoutMs = 120000) {
  const r = await call('POST', `${DATA}/ai/v1/collections/docs/documents`, { token, body });
  if (r.status >= 300) return r;
  let doc = r.body;
  const until = Date.now() + timeoutMs;
  while (!['ready', 'failed'].includes(doc.status) && Date.now() < until) {
    await new Promise((res) => setTimeout(res, 1500));
    doc = (await call('GET', `${DATA}/ai/v1/collections/docs/documents/${doc.id}`, { token })).body;
  }
  return { status: 200, body: doc };
}
