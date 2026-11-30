import invitations from '../src/workspace-invitations.js';
import {landingUrl} from './staff-invitation-link.mjs';
export {parseStaffInvitationLink} from './staff-invitation-link.mjs';

const prefix = '#invite=';
const categoryAliases = new Map([['cafe', 'Café'], ['bakery', 'Bakery'], ['restaurant', 'Restaurant']]);

function messageFor({invitation, recipient, businessName, businessType}, base) {
  const category = typeof businessType === 'string' && !/\p{Cc}/u.test(businessType)
    ? categoryAliases.get(businessType) ?? businessType.trim()
    : 'Unspecified';
  return {
    to: recipient,
    subject: 'Your VELORA Staff invitation',
    text: [
      `You have been invited to join ${businessName} as Staff in VELORA.`,
      `Workspace category: ${category || 'Unspecified'}`,
      '',
      ...(base ? [`Accept Invitation: ${base}${prefix}${invitation.code}`] : []),
      `Invitation code: ${invitation.code}`,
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
