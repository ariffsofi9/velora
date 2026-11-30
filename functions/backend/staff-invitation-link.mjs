export const fragmentPattern = /^#invite=([a-f0-9]{32}\.[a-f0-9]{64})(?![\s\S])/;

export function landingUrl(value) {
  let url;
  try {
    if (typeof value === 'string') url = new URL(value);
  } catch {
    // Reject malformed and non-canonical configuration identically.
  }
  if (!url || url.protocol !== 'https:' || url.port || url.username ||
      url.password || !url.hostname.includes('.') || url.search || url.hash ||
      url.href !== value || !/^\/(?:[\w-]+\/)*[\w-]+$/.test(url.pathname)) {
    throw new TypeError('Canonical HTTPS invitation landing URL required.');
  }
  return url.href;
}

export function parseStaffInvitationLink(value, approvedLanding) {
  const base = landingUrl(approvedLanding);
  if (typeof value !== 'string' || !value.startsWith(base)) return null;
  return fragmentPattern.exec(value.slice(base.length))?.[1] ?? null;
}
