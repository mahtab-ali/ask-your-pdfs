// Step 3: email-code sign-in. Needs Test Mode on (every code is 1234).
import { requireConfig, result, signIn, USER_A } from './lib.mjs';

requireConfig();
try {
  const { token, user } = await signIn(USER_A);
  result(!!token && !!user?.id, `signed in as ${user?.email} with an email code (Test Mode)`);
} catch (e) {
  result(false, e.message);
}
