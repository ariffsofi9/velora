import {fragmentPattern, landingUrl} from '../backend/staff-invitation-link.mjs';

// Exact-address landing. Invitation redemption remains authenticated.
export function createStaffInvitationLanding(approvedLanding) {
  const address = landingUrl(approvedLanding);
  return request => {
    const headers = {
      'cache-control': 'no-store', 'referrer-policy': 'no-referrer',
      'x-content-type-options': 'nosniff', 'x-robots-tag': 'noindex, nofollow',
      'cross-origin-opener-policy': 'same-origin',
    };
    if (request.url !== address) return new Response(null, {status: 404, headers});
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response(null, {status: 405, headers: {...headers, allow: 'GET, HEAD'}});
    }
    const nonce = crypto.randomUUID();
    headers['content-security-policy'] = `default-src 'none'; script-src 'nonce-${nonce}'; style-src 'nonce-${nonce}'; img-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`;
    headers['content-type'] = 'text/html; charset=utf-8';
    if (request.method === 'HEAD') return new Response(null, {headers});
    return new Response(`<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Staff invitation · VELORA</title>
<script nonce="${nonce}">
(() => {
  let code;
  function clear() {
    code = null;
    const output = document.getElementById('code');
    if (output) output.textContent = '';
    const reveal = document.getElementById('reveal');
    if (reveal) reveal.hidden = true;
  }
  function capture() {
    clear();
    const fragment = location.hash;
    if (!fragment) return;
    try { history.replaceState(null, '', location.pathname); } catch { return; }
    code = ${fragmentPattern}.exec(fragment)?.[1] ?? null;
    const reveal = document.getElementById('reveal');
    if (reveal) reveal.hidden = !code;
  }
  capture();
  addEventListener('pagehide', clear);
  addEventListener('hashchange', capture);
  addEventListener('DOMContentLoaded', () => {
    const reveal = document.getElementById('reveal');
    reveal.hidden = !code;
    reveal.addEventListener('click', () => {
      if (code) document.getElementById('code').textContent = code;
      reveal.hidden = true;
    });
  });
})();
</script>
<link rel="icon" href="data:,">
<style nonce="${nonce}">body{max-width:34rem;margin:12vh auto;padding:0 1.25rem;font:1rem/1.6 system-ui;color:#302820;background:#FAF7F2}button{font:inherit;padding:.8rem 1.2rem;cursor:pointer;background:#885B42;color:white;border:0;border-radius:10px}output{display:block;overflow-wrap:anywhere}</style>
</head><body><main><p>VELORA</p><h1>Join your workspace</h1>
<p>New to VELORA? Register with your invited email, choose your password and verify the address.</p>
<p>On the VELORA Login Page, enter your email and password and choose <strong>Sign in to join with an invitation</strong>.</p>
<p>In Join workspace, enter your invitation code and select <strong>Redeem invitation</strong>. You can reopen your original invitation email after registration or installation to get the code again.</p>
<p>If you need the Android app, ask your workspace Owner for the approved installation instructions.</p>
<button id="reveal" type="button" hidden>Show invitation code</button><output id="code" aria-live="polite"></output>
</main></body></html>`, {headers});
  };
}
