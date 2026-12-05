export function createBrevoInvitationDispatch({apiKey, sender, senderName = 'VELORA', fetchImpl}) {
  if (typeof apiKey !== 'string' || !apiKey.trim() || /\s/.test(apiKey) ||
      typeof sender !== 'string' || !/^[^@\s<>]+@[^@\s<>]+\.[^@\s<>]+$/.test(sender) ||
      typeof senderName !== 'string' || !senderName.trim() || /\p{Cc}/u.test(senderName) ||
      typeof fetchImpl !== 'function') {
    throw new TypeError('Invitation sender configuration is incomplete.');
  }
  return async (message, {idempotencyKey, signal}) => {
    const match = /^(?:staff-invitation\/([0-9a-f]{32})|staff-removal\/([0-9a-f]{64}))$/.exec(idempotencyKey);
    if (!match || signal?.aborted) return 'not-attempted';
    // Format the random invitation ID or removal receipt hash as a stable UUID.
    const id = match[1] ?? match[2].slice(0, 32);
    const variant = (8 | (parseInt(id[16], 16) & 3)).toString(16);
    const uuid = [id.slice(0, 8), id.slice(8, 12), '4' + id.slice(13, 16),
      variant + id.slice(17, 20), id.slice(20)].join('-');
    try {
      const response = await fetchImpl('https://api.brevo.com/v3/smtp/email', {
        // Workers support manual redirects. Keep the API key and payload at Brevo's configured endpoint.
        method: 'POST', redirect: 'manual', signal,
        headers: {'api-key': apiKey, 'content-type': 'application/json', accept: 'application/json'},
        body: JSON.stringify({
          sender: {name: senderName.trim(), email: sender},
          to: [{email: message.to, contactPixelTrackingConsent: false}],
          subject: message.subject, textContent: message.text,
          ...(typeof message.html === 'string' ? {htmlContent: message.html} : {}),
          headers: {idempotencyKey: uuid},
        }),
      });
      if ([401, 403, 429].includes(response.status)) return 'rejected';
      if (response.status !== 201 && response.status !== 400) return 'unknown';
      const result = await response.json();
      if (response.status === 201 && typeof result?.messageId === 'string' &&
          result.messageId.trim().length > 0) return 'accepted';
      if (response.status === 400 && ['invalid_parameter', 'missing_parameter'].includes(result?.code)) {
        return 'rejected';
      }
      // A duplicate response may follow an accepted first attempt.
      return 'unknown';
    } catch {
      return 'unknown';
    }
  };
}
