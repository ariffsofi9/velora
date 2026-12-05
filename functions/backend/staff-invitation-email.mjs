import invitations from '../src/workspace-invitations.js';
import {landingUrl} from './staff-invitation-link.mjs';
export {parseStaffInvitationLink} from './staff-invitation-link.mjs';

const prefix = '#invite=';
const categoryAliases = new Map([['cafe', 'Café'], ['bakery', 'Bakery'], ['restaurant', 'Restaurant']]);

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, char => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;',
    '"': '&quot;', "'": '&#39;',
  })[char]);
}

function messageFor({invitation, recipient, businessName, businessType}, base) {
  const category = typeof businessType === 'string' && !/\p{Cc}/u.test(businessType)
    ? categoryAliases.get(businessType) ?? businessType.trim()
    : 'Unspecified';
  const link = base ? `${base}${prefix}${invitation.code}` : undefined;
  const manualCode = invitation.shortCode ?? invitation.code;
  const expiry = new Intl.DateTimeFormat('en-MY', {
    timeZone: 'Asia/Kuala_Lumpur',
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(new Date(invitation.expiresAt));

  const html = `<div style="max-width:520px;margin:auto;padding:24px;font-family:Arial,sans-serif;color:#302820">
    <p style="color:#885B42;font-size:20px;font-weight:bold">VELORA</p>
    <h1 style="font-size:24px">Join your workspace</h1>
    <p>You have been invited to join <strong>${escapeHtml(businessName)}</strong>.</p>
    <div style="background:#FAF7F2;padding:16px;border-radius:12px">
      <p>Role: Staff</p>
      <p>Business: ${escapeHtml(category || 'Unspecified')}</p>
      <p>Expires: ${escapeHtml(expiry)} (MYT)</p>
    </div>
    ${link
      ? `<p style="margin:24px 0"><a href="${escapeHtml(link)}" style="display:inline-block;background:#885B42;color:#fff;padding:14px 24px;border-radius:10px;text-decoration:none">Accept Invitation</a></p>
         <p>Open VELORA, choose Join with an Invitation, then use the invitation from your email.</p>
         <p>Manual code:</p><p style="font-size:26px;font-weight:bold;letter-spacing:4px;overflow-wrap:anywhere">${escapeHtml(manualCode)}</p>`
      : `<p>Invitation code:</p><p style="font-size:26px;font-weight:bold;overflow-wrap:anywhere">${escapeHtml(manualCode)}</p>`}
    <p>Use your invited email address. Verify your email before joining.</p>
    <p>Open VELORA and choose Join with an Invitation.</p>
    <p style="font-size:12px;color:#666">Keep this invitation private. If you were not expecting it, ignore this email.</p>
  </div>`;

  return {
    to: recipient,
    subject: 'Your VELORA Staff invitation',
    html,
    text: [
      `You have been invited to join ${businessName} as Staff in VELORA.`,
      `Workspace category: ${category || 'Unspecified'}`,
      '',
      ...(base ? [`Accept Invitation: ${base}${prefix}${invitation.code}`] : []),
      `Invitation code: ${manualCode}`,
      `Expires at ${invitation.expiresAt} (UTC).`,
      '',
      'On the VELORA Login page, choose Join with an Invitation.',
      'New to VELORA? Register with the invited email and verify it. Already registered? Choose Log in to join.',
      'Enter your invitation code and choose Redeem invitation. Use Log In for future sign-ins.',
      '',
      'If you were not expecting this invitation, ignore this message.',
    ].join('\n'),
  };
}

// Dispatch must report "rejected"
// only when acceptance is definitely ruled out. All ambiguity remains unknown.
export function createStaffInvitationEmail({approvedLanding, dispatch, timeoutMs = 5000} = {}) {
  const base = approvedLanding === undefined ? undefined : landingUrl(approvedLanding);
  if (typeof dispatch !== 'function' || !Number.isSafeInteger(timeoutMs) ||
      timeoutMs < 1 || timeoutMs > 10000) throw new TypeError('Bounded email dispatch required.');

  return async options => {
    const issued = await invitations.createStaffInvitationForDelivery(options);
    const {invitation} = issued;
    if (!issued.businessName) return {invitation, delivery: 'unavailable'};
    const now = (options.now ?? (() => new Date()))().getTime();
    if (!(now < Date.parse(invitation.expiresAt))) {
      return {invitation, delivery: 'not-attempted'};
    }
    const delivery = await dispatchStaffEmail(dispatch, messageFor(issued, base),
      `staff-invitation/${invitation.invitationId}`, timeoutMs);
    return {invitation, delivery};
  };
}

export async function dispatchStaffEmail(dispatch, message, idempotencyKey, timeoutMs = 5000) {
  const controller = new AbortController();
  let timer;
  try {
    const deadline = new Promise(resolve => {
      timer = setTimeout(() => {
        resolve('unknown');
        controller.abort();
      }, timeoutMs);
    });
    const result = await Promise.race([deadline,
      dispatch(message, {idempotencyKey, signal: controller.signal})]);
    return ['accepted', 'rejected', 'not-attempted'].includes(result) ? result : 'unknown';
  } catch {
    return 'unknown';
  } finally {
    clearTimeout(timer);
  }
}
