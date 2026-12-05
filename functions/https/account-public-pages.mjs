// Public, read-only pages. Account mutations happen only in Firebase Auth.
const fingerprint = 'D3:4D:11:0B:A4:2E:B6:1D:5A:36:43:A9:E8:A9:AC:49:E1:48:E0:07:4A:B1:32:68:40:15:64:49:8A:BB:40:3D';
const keyHashes = ['7654950e83a26f28660e141e1a09f2f29ae7202534effeb4598ceac1d95a1930', 'dab33a4085b7fed20804fa871d298a3211839e8c114247b04bf20d2e971faa2b'];
const headers = {'cache-control': 'no-store', 'referrer-policy': 'no-referrer',
  'x-content-type-options': 'nosniff', 'x-robots-tag': 'noindex, nofollow',
  'cross-origin-opener-policy': 'same-origin'};

export function createAccountPublicPages(publicOrigin) {
  return request => {
    const url = new URL(request.url);
    if (url.origin !== publicOrigin || url.username || url.password || url.hash) return null;
    const host = request.headers.get('host')?.toLowerCase();
    if (host && host !== url.host && host !== `${url.host}:443`) return null;
    const path = url.pathname;
    if (!['/.well-known/assetlinks.json', '/account/action', '/account/open'].includes(path)) return null;
    if (path !== '/account/action' && url.search) return new Response(null, {status: 404, headers});
    if (!['GET', 'HEAD'].includes(request.method)) return new Response(null, {status: 405, headers: {...headers, allow: 'GET, HEAD'}});
    const head = request.method === 'HEAD';
    if (path === '/.well-known/assetlinks.json') {
      return new Response(head ? null : JSON.stringify([{
        relation: ['delegate_permission/common.handle_all_urls'],
        target: {namespace: 'android_app', package_name: 'com.example.velora', sha256_cert_fingerprints: [fingerprint]},
      }]), {headers: {...headers, 'content-type': 'application/json; charset=utf-8'}});
    }
    const nonce = crypto.randomUUID();
    const policy = `default-src 'none'; script-src 'nonce-${nonce}' https://www.gstatic.com; style-src 'nonce-${nonce}'; connect-src https://identitytoolkit.googleapis.com https://securetoken.googleapis.com; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`;
    const body = path === '/account/open'
      ? '<h1>Open VELORA</h1><p>Open the installed Android app from your home screen. If it is not installed, ask your workspace Owner for the approved APK.</p>'
      : `<h1 id="title">Account recovery</h1><p id="status" role="status" aria-live="polite">Checking your link…</p>
<form id="reset" hidden><label for="password">New password</label><input id="password" type="password" autocomplete="new-password" minlength="6" required>
<label for="confirm">Confirm password</label><input id="confirm" type="password" autocomplete="new-password" minlength="6" required>
<label class="check"><input id="show" type="checkbox"> Show passwords</label><button id="save" type="submit">Reset password</button></form>
<button id="apply" type="button" hidden>Confirm account action</button><a id="open" href="/account/open">Open VELORA</a>
<script nonce="${nonce}">
(async () => {
  const el = id => document.getElementById(id);
  const status = el('status'), form = el('reset'), apply = el('apply');
  const params = new URLSearchParams(location.search);
  const mode = params.get('mode'), key = params.get('apiKey');
  let code = params.get('oobCode'), alive = true;
  const wipe = () => { code = null; el('password').value = ''; el('confirm').value = ''; };
  const stop = message => { wipe(); form.hidden = true; apply.hidden = true; status.textContent = message; };
  addEventListener('pagehide', () => { alive = false; wipe(); });
  addEventListener('pageshow', event => { if (event.persisted) location.reload(); });
  try { history.replaceState(null, '', location.pathname); } catch { stop('Please reopen your email link.'); return; }
  if (['mode','apiKey','oobCode'].some(name => params.getAll(name).length !== 1) ||
      !key || !/^AIza[A-Za-z0-9_-]{35}$/.test(key) || !code || code.length > 2048 || /\\s/.test(code)) {
    stop('This link is invalid. Request a new link in VELORA.'); return;
  }
  params.delete('oobCode');
  const operations = {verifyEmail: 'VERIFY_EMAIL', recoverEmail: 'RECOVER_EMAIL',
    verifyAndChangeEmail: 'VERIFY_AND_CHANGE_EMAIL', revertSecondFactorAddition: 'REVERT_SECOND_FACTOR_ADDITION'};
  try {
    const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(key));
    const hash = Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2,'0')).join('');
    const approvedKeyHashes = ${JSON.stringify(keyHashes)};
    if (!approvedKeyHashes.includes(hash)) { stop('This link is not configured for VELORA. Request a new link.'); return; }
    const [{initializeApp}, sdk] = await Promise.all([
      import('https://www.gstatic.com/firebasejs/12.0.0/firebase-app.js'),
      import('https://www.gstatic.com/firebasejs/12.0.0/firebase-auth.js'),
    ]);
    if (!alive) return;
    const auth = sdk.initializeAuth(initializeApp({apiKey: key, projectId: 'velora-73222'}), {persistence: sdk.inMemoryPersistence});
    const failure = error => {
      if (!alive) return;
      if (['auth/expired-action-code','auth/invalid-action-code','auth/user-disabled','auth/user-not-found'].includes(error?.code)) {
        stop('This link has expired or has already been used. Request a new link in VELORA.');
      } else {
        status.textContent = error?.code === 'auth/weak-password' || error?.code === 'auth/password-does-not-meet-requirements'
          ? 'Choose a stronger password.' : 'Unable to complete the action. Check your connection or request a new link.';
      }
    };
    if (mode === 'resetPassword') {
      el('title').textContent = 'Reset password';
      await sdk.verifyPasswordResetCode(auth, code);
      if (!alive) return;
      status.textContent = 'Choose a new password for your VELORA account.';
      form.hidden = false;
      el('show').onchange = () => { el('password').type = el('confirm').type = el('show').checked ? 'text' : 'password'; };
      form.onsubmit = async event => {
        event.preventDefault();
        if (!alive || !code || el('save').disabled) return;
        const password = el('password').value;
        if (password !== el('confirm').value) { status.textContent = 'Passwords do not match.'; return; }
        if (password.length < 6) { status.textContent = 'Use at least 6 characters.'; return; }
        el('save').disabled = true;
        try { await sdk.confirmPasswordReset(auth, code, password); if (alive) stop('Password updated. Open VELORA and log in.'); }
        catch (error) { failure(error); } finally { el('save').disabled = false; }
      };
    } else if (Object.hasOwn(operations, mode)) {
      const info = await sdk.checkActionCode(auth, code);
      if (!alive) return;
      if (info.operation !== operations[mode]) { stop('This link does not match the requested action.'); return; }
      el('title').textContent = mode === 'verifyEmail' ? 'Verify email' : 'Confirm account change';
      status.textContent = mode === 'recoverEmail'
        ? 'Restore your previous email if you did not authorize the change.'
        : mode === 'revertSecondFactorAddition'
          ? 'Remove the newly added sign-in factor if you did not authorize it.'
          : 'Confirm this action only if you requested it.';
      apply.hidden = false;
      apply.onclick = async () => {
        if (!alive || !code || apply.disabled) return;
        apply.disabled = true;
        try { await sdk.applyActionCode(auth, code); if (alive) stop('Account action completed. Return to VELORA.'); }
        catch (error) { failure(error); } finally { apply.disabled = false; }
      };
    } else { stop('Unsupported account action. Request a new link in VELORA.'); }
  } catch (error) {
    if (alive) stop(['auth/expired-action-code','auth/invalid-action-code'].includes(error?.code)
      ? 'This link has expired or has already been used. Request a new link in VELORA.'
      : 'Unable to check this link. Reopen the email or request a new link.');
  }
})();
</script>`;
    const html = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>VELORA Account</title><style nonce="${nonce}">
:root{color-scheme:light dark;--bg:#fbf9f5;--fg:#302820;--panel:#fff;--accent:#875c44;--border:#d8cfc5}@media(prefers-color-scheme:dark){:root{--bg:#211d19;--fg:#f6eee6;--panel:#2c2621;--accent:#d4aa8c;--border:#66594f}}*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:14px/1.6 system-ui}main{max-width:420px;margin:8vh auto;padding:24px}h1{font-size:24px;line-height:1.3}strong{letter-spacing:2px;color:var(--accent)}label{display:block;margin-top:14px}input:not([type=checkbox]){width:100%;min-height:52px;border:1px solid var(--border);border-radius:12px;padding:12px;font:inherit;background:var(--panel);color:var(--fg)}button,a{display:block;width:100%;text-align:center;margin-top:16px;padding:13px;border-radius:12px;font:600 14px system-ui}button{background:var(--accent);color:var(--bg);border:0;cursor:pointer}a{color:var(--accent);border:1px solid var(--border);text-decoration:none}[hidden]{display:none!important}button:disabled{opacity:.55}.check{display:flex;gap:8px;align-items:center}</style></head><body><main><strong>VELORA</strong>${body}</main></body></html>`;
    return new Response(head ? null : html, {headers: {...headers, 'content-type': 'text/html; charset=utf-8', 'content-security-policy': policy}});
  };
}
