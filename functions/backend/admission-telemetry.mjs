const stages = new Set([
  'worker-local-limit',
  'request-local-limit',
  'request-shared-limit',
  'request-uid-limit',
  'shared-project-limit',
  'shared-pre-auth-limit',
  'shared-record-limit',
  'per-uid-limit',
  'release-acknowledged',
  'release-unconfirmed',
]);
const fields = [
  'active', 'limit', 'project', 'preAuth', 'reserved', 'running', 'closed',
  'runningUnattributed', 'runningPastReplay', 'runningPastReplayOneMinute',
];
const scopes = new Set(['workspace-create', 'staff']);

// At most one event per stage per minute in this runtime. Reading optional
// counters is deferred until an event will actually be emitted.
export function createAdmissionTelemetry({
  now = Date.now, log = event => console.log(event),
} = {}) {
  const last = new Map();
  return (stage, readCounts, scope) => {
    try {
      if (!stages.has(stage)) return;
      const time = now();
      const safeScope = scopes.has(scope) ? scope : undefined;
      const key = safeScope === undefined ? stage : `${stage}:${safeScope}`;
      if (last.has(key) && time - last.get(key) < 60000) return;
      last.set(key, time);
      const event = {event: 'admission', stage};
      if (safeScope !== undefined) event.scope = safeScope;
      try {
        const counts = readCounts?.();
        for (const field of fields) {
          const value = counts?.[field];
          if (Number.isSafeInteger(value) && value >= 0) event[field] = value;
        }
      } catch { /* The stage is still useful without occupancy. */ }
      log(event);
    } catch { /* Telemetry never changes an admission or release outcome. */ }
  };
}

export const recordAdmission = createAdmissionTelemetry();
