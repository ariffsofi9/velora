import groq from '../src/secure-groq-handler.js';
import {readPromotionMonth, readBusinessMonth} from './sales-http.mjs';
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
  const observeProvider = realWorker ? event => console.info(event) : undefined;
  const handler = groq.createSecureGroqHandler({store, quota, now, transport, getSecret, isProviderLimited, timeoutMs, historyEnabled: !!realWorker, workspaceAttemptQuota: !!realWorker,
    observeProvider,
    diagnose: realWorker ? (stage, category) => console.info({event: 'recipe-generation-failure', stage, category}) : undefined,
    getAccount: uid => bounded(() => getAccount(uid), accountTimeoutMs, 'account')});
  const requireAccount = async (auth, report) => {
      const reject = category => {
        report?.(category);
        throw new groq.SecureGroqError('unauthenticated');
      };
      if (typeof auth?.uid !== 'string' ||
          !/^[A-Za-z0-9_-]{1,128}$/.test(auth.uid) ||
          auth.token?.email_verified !== true ||
          !Number.isSafeInteger(auth.token?.auth_time) ||
          auth.token.auth_time < 0) reject('token-rejected');

      const lookupFailed = Symbol();
      let user;
      try {
        user = await bounded(async () => {
          try { return await getAccount(auth.uid); }
          catch (_) { return lookupFailed; }
        }, accountTimeoutMs, 'account');
      } catch (_) {
        reject('lookup-deadline');
      }
      if (user === lookupFailed) reject('lookup-failed');

      if (!user || user.uid !== auth.uid ||
          user.disabled !== false ||
          user.emailVerified !== true) reject('account-rejected');

      if (user.tokensValidAfterTime != null) {
        const validAfter = Date.parse(user.tokensValidAfterTime);
        if (!Number.isFinite(validAfter) ||
            auth.token.auth_time * 1000 < validAfter) reject('token-rejected');
      }
      report?.('verified');
  };
  const smartMenu = realWorker ? groq.createSmartMenuLifecycle({
    quota, transport, getSecret, isProviderLimited, timeoutMs, requireAccount, observeProvider,
    readTrustedInventory: ({auth, expected}) => quota.inspectWorkspace({auth, expected,
      read: async (tx, current, cafe) => {
        const docs = await tx.inventory(current.cafeId, 101);
        return {items: groq.smartMenuInventory(docs, current.cafeId), businessType: cafe?.businessType};
      },
    }),
  }) : undefined;
  const promotion = realWorker ? groq.createPromotionLifecycle({
    requireContinuation: true,
    now,
    quota, transport, getSecret, isProviderLimited, timeoutMs, requireAccount, observeProvider,
    readTrustedMonth: async ({
      auth, expected, month, resultVersion = 1, scoped, historical = false
    }) => {
      try {
        return resultVersion === 2
          ? await readBusinessMonth(store, auth, expected, month, now, scoped, historical)
          : await readPromotionMonth(store, auth, expected, month);
      } catch (error) {
        if (['invalid-argument', 'unauthenticated',
             'permission-denied', 'not-found',
             'failed-precondition', 'data-loss',
             'resource-exhausted', 'aborted',
             'unavailable'].includes(error?.code)) {
          throw new groq.SecureGroqError(error.code);
        }
        throw new groq.SecureGroqError('unavailable');
      }
    },
  }) : undefined;

  return createAuthenticatedJsonHttp({projectId, storeProjectId, verifyIdentity,
    verificationTimeoutMs, bodyTimeoutMs, cleanupTimeoutMs,
    domainReason: error => realWorker ? error.reason : undefined,
    ...(scheduleTimeout === undefined ? {} : {scheduleTimeout}),
    domainErrorTypes: [groq.SecureGroqError], domainStatuses: {...DOMAIN_HTTP_STATUSES, aborted: 409,
      ...(realWorker ? {'data-loss': 422, 'provider-rejected': 424, 'provider-timeout': 504} : {})},
    routes: new Map((realWorker ? ['issue', 'generate', 'status', 'history', 'quota', 'promotion', 'smart-menu'] : ['issue', 'generate']).map(operation => [operation === 'history' ? '/recipes/history' : `/ai/${operation}`, async ({auth, data, accept}) => {
      // Operation comes exclusively from the route; even an identical client
      // selector is rejected instead of silently overriding a privileged field.
      if (Object.hasOwn(data, 'operation')) throw new groq.SecureGroqError('invalid-argument');
      if (operation === 'promotion' || operation === 'smart-menu') {
        const {action, ...payload} = data;
        if (!(operation === 'promotion' ? ['issue', 'generate', 'status', 'settle'] : ['issue', 'generate', 'status']).includes(action)) {
          throw new groq.SecureGroqError('invalid-argument');
        }
        try {
          if (operation === 'promotion' &&
              !(payload.resultVersion === 2 &&
                payload.continuation === true &&
                ['en', 'ms'].includes(payload.adviceLocale) &&
                (!Object.hasOwn(payload, 'period') ||
                  ['weekly', 'monthly'].includes(payload.period)))) {
            await quota.inspectWorkspace({
              auth,
              expected: {
                expectedCafeId: payload.expectedCafeId,
                expectedMembershipGeneration: payload.expectedMembershipGeneration,
              },
              read: async (_tx, current) => {
                if (current.uid !== current.ownerUid) {
                  throw new quotaDomain.AiQuotaError('permission-denied');
                }
              },
            });
          }
          return await (operation === 'smart-menu' ? smartMenu : promotion)({
            auth,
            data: {...payload, operation: action},
          });
        } catch (error) {
          if (error instanceof quotaDomain.AiQuotaError) {
            throw new groq.SecureGroqError(error.code, error.reason);
          }
          throw error;
        }
      }
      const classified = (operation === 'generate' || operation === 'status') &&
        accept === 'application/vnd.velora.recipe-v2+json' && data.maxRecipes === 1;
      return handler({auth, data: {...data, ...(classified && !Object.hasOwn(data, 'recipeFormat') ? {recipeFormat: 2} : {}), operation}});
    }]))});
}
