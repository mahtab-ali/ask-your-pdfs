// Step 4: the 'docs' bucket is private. A's upload is listed for A and invisible to B and to the public.
import { DATA, SLUG, call, requireConfig, result, signIn, textPdf, upload, USER_A, USER_B } from './lib.mjs';

requireConfig();
const a = await signIn(USER_A);
const b = await signIn(USER_B);
const path = `user-${a.user.id}/verify-private.pdf`;
const up = await upload(a.token, path, textPdf('Private test file for user A.'));
if (up.status >= 300) result(false, `upload as A: ${up.status} (does the private bucket 'docs' exist?)`);
const names = (r) => (Array.isArray(r.body) ? r.body : []).map((f) => f.path || f.name || '');
const la = await call('GET', `${DATA}/storage/docs`, { token: a.token });
const lb = await call('GET', `${DATA}/storage/docs`, { token: b.token });
const pub = await call('GET', `https://api.nestcore.io/api/public/${SLUG}/storage/docs/${path}`);
const aSees = names(la).some((n) => n.endsWith('verify-private.pdf'));
const bSees = names(lb).some((n) => n.includes(a.user.id));
result(aSees && !bSees && pub.status >= 400, `A sees own file: ${aSees}; B sees A's file: ${bSees}; public URL answers ${pub.status}`);
