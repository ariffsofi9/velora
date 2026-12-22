import groq from '../src/secure-groq-handler.js';
import quotaDomain from '../src/ai-quota.js';
import {bounded, requireBackendProject, validBudget} from '../backend/backend-errors.mjs';
import {createAuthenticatedJsonHttp, DOMAIN_HTTP_STATUSES} from './authenticated-json-http.mjs';

// Provider and secret dependencies come exclusively from trusted composition.
// The canonical handler owns digest, admission, fencing and output validation.
export function createAiHttp({projectId, storeProjectId, realWorker, verifyIdentity, store,
  getAccount, transport, getSecret, isProviderLimited, now = Date.now, timeoutMs = 15000,
  accountTimeoutMs = 5000, verificationTimeoutMs = 5000, bodyTimeoutMs = 5000,
  cleanupTimeoutMs = 100, scheduleTimeout} = {}) {
  requireBackendProject(projectId, realWorker);
  if (typeof store?.runTransaction !== 'function' || store.projectId !== projectId ||
      typeof getAccount !== 'function' || getAccount.projectId !== projectId ||
      typeof transport !== 'function' || typeof getSecret !== 'function' ||
      (isProviderLimited !== undefined && typeof isProviderLimited !== 'function') ||
      typeof now !== 'function' || !validBudget(accountTimeoutMs)) {
    throw Error('Explicit AI dependencies required');
  }
  const quota = quotaDomain.createAiQuota({store, now, requirePayloadDigest: true,
    recoverOnIssue: !!realWorker, workspaceAttemptQuota: !!realWorker});
  const handler = groq.createSecureGroqHandler({store, quota, now, transport, getSecret, isProviderLimited, timeoutMs, historyEnabled: !!realWorker, workspaceAttemptQuota: !!realWorker,
    diagnose: realWorker ? (stage, category) => console.info({event: 'recipe-generation-failure', stage, category}) : undefined,
    getAccount: uid => bounded(() => getAccount(uid), accountTimeoutMs, 'account')});
  return createAuthenticatedJsonHttp({projectId, storeProjectId, verifyIdentity,
    verificationTimeoutMs, bodyTimeoutMs, cleanupTimeoutMs,
    domainReason: error => realWorker ? error.reason : undefined,
    ...(scheduleTimeout === undefined ? {} : {scheduleTimeout}),
    domainErrorTypes: [groq.SecureGroqError], domainStatuses: {...DOMAIN_HTTP_STATUSES, aborted: 409,
      ...(realWorker ? {'data-loss': 422, 'provider-rejected': 424, 'provider-timeout': 504} : {})},
    routes: new Map((realWorker ? ['issue', 'generate', 'status', 'history', 'quota'] : ['issue', 'generate']).map(operation => [operation === 'history' ? '/recipes/history' : `/ai/${operation}`, ({auth, data, accept}) => {
      // Operation comes exclusively from the route; even an identical client
      // selector is rejected instead of silently overriding a privileged field.
      if (Object.hasOwn(data, 'operation')) throw new groq.SecureGroqError('invalid-argument');
      const classified = (operation === 'generate' || operation === 'status') &&
        accept === 'application/vnd.velora.recipe-v2+json' && data.maxRecipes === 1;
      return handler({auth, data: {...data, ...(classified && !Object.hasOwn(data, 'recipeFormat') ? {recipeFormat: 2} : {}), operation}});
    }]))});
}
