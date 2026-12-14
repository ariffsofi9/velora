import {BackendError, requireBackendProject} from './backend-errors.mjs';
import {createGoogleHttp} from './google-http.mjs';
import {createGoogleOAuth} from './google-oauth.mjs';
import {createFirebaseAccounts, createFirebaseIdentity} from './firebase-identity.mjs';
import {createFirestoreStore} from './firestore-store.mjs';
import {createInventoryHttp, realRecipeStockOutModes, recipeStockOutDispatchEnabled} from '../https/inventory-http.mjs';
import {createInvitationHttp, createInvitationAccountResolver} from '../https/invitation-http.mjs';
import {createWorkspaceHttp} from '../https/workspace-http.mjs';
import {createStaffHttp} from '../https/staff-http.mjs';
import {createMenuHttp} from '../https/menu-http.mjs';
import {createAiHttp} from '../https/ai-http.mjs';
import {createSavedRecipesHttp} from '../https/saved-recipes-http.mjs';
import {createHttpPolicy} from './http-policy.mjs';
import {createStaffInvitationLanding} from '../https/staff-invitation-landing.mjs';
import membership from '../src/membership-generation.js';
import {createAccountPublicPages} from '../https/account-public-pages.mjs';

const inventoryRoutes = ['/inventory/create', '/inventory/update', '/inventory/adjust-stock', '/inventory/lifecycle', '/inventory/reconcile'];
const invitationRoutes = ['/staff/create', '/staff/revoke', '/staff/redeem', '/staff/reconcile'];
const workspaceRoutes = ['/workspace/create'];
const staffRoutes = ['/staff/list', '/staff/remove', '/staff/remove/reconcile'];
const menuRoutes = ['/menu/create', '/menu/get', '/menu/list', '/menu/update', '/menu/lifecycle'];
const aiRoutes = ['/ai/issue', '/ai/generate', '/recipes/history'];
const recipeRoutes = ['/recipes/save', '/recipes/list', '/recipes/get', '/recipes/lifecycle', '/recipes/reconcile'];

// TEST uses injected offline dependencies. REAL requires a trusted Worker
// capability. No listener, credential discovery or Functions SDK.
export function createApplication({projectId, publicOrigin, allowedOrigins, enableLocalFrontend, transport, credential,
  accessToken: injectedAccessToken, realWorker, createRealAccessToken,
  now = Date.now, maxConcurrent = 8, admission, httpTimeoutMs = 5000, identityTimeoutMs = 5000,
  verificationTimeoutMs = 5000, bodyTimeoutMs = 5000, cleanupTimeoutMs = 100,
  transactionTimeoutMs = 20000, rpcTimeoutMs = 5000, maxResponseBytes = 262144,
  workspaceIdFactory, allowInvitationRejoin = false, enableSavedRecipes = false, ai, emailDispatch,
  onRemovalEmail, enableInvitationLinks = false, enableRecipeStockOut = false, recipeQualification} = {}) {
  requireBackendProject(projectId, realWorker);
  if (typeof enableInvitationLinks !== 'boolean' || typeof enableSavedRecipes !== 'boolean') throw new BackendError('configuration', 'invalid-configuration');
  if (typeof enableRecipeStockOut !== 'boolean' || (realWorker && enableRecipeStockOut) ||
      (recipeQualification !== undefined &&
        (!realWorker || !realRecipeStockOutModes.includes(recipeQualification)))) {
    throw new BackendError('configuration', 'invalid-configuration');
  }
  const enabledInventoryRoutes = enableRecipeStockOut || recipeStockOutDispatchEnabled(recipeQualification)
    ? [...inventoryRoutes, '/inventory/recipe-stock-out'] : inventoryRoutes;
  const hasCredential = credential !== undefined;
  const hasProvider = injectedAccessToken !== undefined;
  const invalidCredentials = realWorker
    ? hasCredential || hasProvider || typeof createRealAccessToken !== 'function' || admission !== realWorker.admission ||
      allowInvitationRejoin
    : createRealAccessToken !== undefined || hasCredential === hasProvider ||
      (hasCredential && credential?.projectId !== projectId) ||
      (hasProvider && (typeof injectedAccessToken !== 'function' || injectedAccessToken.projectId !== projectId));
  if (typeof now !== 'function' || invalidCredentials) {
    throw new BackendError('configuration', 'invalid-configuration');
  }
  const http = createGoogleHttp({projectId, realWorker, transport, timeoutMs: httpTimeoutMs,
    cleanupTimeoutMs, maxBytes: maxResponseBytes});
  function bindGoogle(attempts, acquireOAuth) {
    const accessToken = realWorker
      ? createRealAccessToken({projectId, realWorker, acquire: realWorker.acquire, acquireOAuth,
        now, timeoutMs: identityTimeoutMs})
      : (hasProvider ? injectedAccessToken : createGoogleOAuth({projectId, http, email: credential.email,
        sign: credential.sign, now, timeoutMs: identityTimeoutMs}));
    const getAccount = createFirebaseAccounts({projectId, realWorker, http, accessToken, allowUnverified: !!realWorker, timeoutMs: identityTimeoutMs});
    const verifyIdentity = createFirebaseIdentity({projectId, realWorker, http, getAccount, now, timeoutMs: identityTimeoutMs});
    const store = createFirestoreStore({projectId, realWorker, http, accessToken, now, timeoutMs: transactionTimeoutMs,
      rpcTimeoutMs, cleanupTimeoutMs, ...(attempts === undefined ? {} : {attempts})});
    return {accessToken, getAccount, verifyIdentity, store};
  }
  const google = bindGoogle();
  const {accessToken, getAccount, verifyIdentity, store} = google;
  if (typeof allowInvitationRejoin !== 'boolean') throw new BackendError('configuration', 'invalid-configuration');
  // Explicit offline-test opt-in only; no environment/client selector. No email
  // lookup provider is constructed or invoked by the default composition.
  const resolveAccount = allowInvitationRejoin ? createInvitationAccountResolver({projectId, http, accessToken,
    getAccount, timeoutMs: identityTimeoutMs}) : undefined;
  const rejoin = {allowRejoin: allowInvitationRejoin, resolveAccount, accountTimeoutMs: identityTimeoutMs};
  const common = {projectId, storeProjectId: store.projectId, verificationTimeoutMs, bodyTimeoutMs, cleanupTimeoutMs};
  const approvedLanding = realWorker ? `${publicOrigin}/staff/accept` : undefined;
  const emailLanding = enableInvitationLinks ? approvedLanding : undefined;
  // Validate the existing boundary's budgets at construction without any I/O.
  createInventoryHttp({...common, verifyIdentity, store, timestamp: store.timestamp,
    toTimestamp: store.toTimestamp, deleteValue: store.deleteValue, enableRecipeStockOut, recipeQualification, now});
  createInvitationHttp({...common, ...rejoin, verifyIdentity, store, now: () => new Date(now()), emailDispatch, approvedLanding: emailLanding});
  createWorkspaceHttp({...common, verifyIdentity, store, timestamp: store.timestamp,
    ...(workspaceIdFactory === undefined ? {} : {idFactory: workspaceIdFactory})});
  createStaffHttp({...common, verifyIdentity, store, timestamp: store.timestamp, getAccount,
    accountTimeoutMs: identityTimeoutMs});
  createMenuHttp({...common, verifyIdentity, store, timestamp: store.timestamp});
  if (enableSavedRecipes) createSavedRecipesHttp({...common, realWorker, verifyIdentity, store, timestamp: store.timestamp});
  // Trusted explicit injection only. Existing callers keep AI unavailable;
  // provider traffic never passes through the Google-only transport.
  if (ai !== undefined && (!ai || typeof ai !== 'object' || Array.isArray(ai) ||
      Object.keys(ai).some(key => !['transport', 'getSecret', 'timeoutMs', 'providerName', 'fallback', 'parallelProviders'].includes(key)))) {
    throw new BackendError('configuration', 'invalid-configuration');
  }
  const aiOptions = ai === undefined ? undefined : {realWorker, transport: ai.transport, getSecret: ai.getSecret,
    ...(ai.timeoutMs === undefined ? {} : {timeoutMs: ai.timeoutMs}),
    providerName: ai.providerName, fallback: ai.fallback, parallelProviders: ai.parallelProviders, now, getAccount,
    accountTimeoutMs: identityTimeoutMs};
  const enabledAiRoutes = realWorker ? [...aiRoutes, '/ai/status', '/ai/quota'] : aiRoutes;
  if (aiOptions) createAiHttp({...common, ...aiOptions, verifyIdentity, store});

  const handler = async request => {
    const path = new URL(request.url).pathname;
    // Keep pending REAL credential and certificate I/O in the request that
    // started it. The outer concurrent admission policy remains shared.
    // Two snapshots may each retry once and still leave room for rollback
    // and fresh account checks within the Workers Free subrequest budget.
    // AI generation spans multiple independent transactions. A contention
    // failure ends that attempt and preserves the ticket's recovery state.
    const attempts = enabledAiRoutes.includes(path) ||
      path === '/inventory/recipe-stock-out' ? 1 :
      path === '/staff/list' || recipeRoutes.includes(path) ? 2 : undefined;
    const {getAccount, verifyIdentity, store} = realWorker
      ? bindGoogle(attempts, request.admission?.acquireOAuth) : google;
    // Each request retains its own verified token/identity. No shared mutable
    // actor context can bleed across concurrent Owner/Staff requests.
    const ownerEligible = !!realWorker && path !== '/staff/redeem' &&
      (path !== '/inventory/recipe-stock-out' ||
        recipeQualification === 'production');
    const provisioning = workspaceRoutes.includes(path);
    let capturedToken, capturedIdentity, ownerCafeId;
    const capture = async token => {
      const identity = await verifyIdentity(token, capturedIdentity ? undefined : request.admission?.preAuth,
        ownerEligible);
      // This flag enables only the Owner path. The transaction below proves
      // current ownership, or provisioning validates absence or existing ownership.
      const auth = identity.token.email_verified === true ? identity :
        Object.freeze({...identity, unverifiedOwner: true});
      capturedToken = token; capturedIdentity = auth;
      return auth;
    };
    // Preserve the trusted verifier binding for the token-based Saved Recipes domain.
    Object.assign(capture, {projectId});
    const runTransaction = path === '/ai/quota' ? store.runReadOnlyTransaction : store.runTransaction;
    const scopedStore = Object.freeze({...store, runTransaction: async callback => {
      if (request.signal?.aborted) throw new BackendError('request', 'unavailable');
      if (!capturedToken || !capturedIdentity) throw new BackendError('identity', 'unauthenticated');
      // Body reading can outlast identity freshness. Reuse the real verifier
      // before transaction dispatch, outside retryable canonical callbacks.
      const current = await verifyIdentity(capturedToken, undefined, ownerEligible);
      if (request.signal?.aborted) throw new BackendError('request', 'unavailable');
      if (current.uid !== capturedIdentity.uid ||
          current.token.email_verified !== capturedIdentity.token.email_verified) {
        throw new BackendError('identity', 'unauthenticated');
      }
      if (!capturedIdentity.unverifiedOwner || provisioning) return runTransaction(callback);
      return runTransaction(async tx => {
        const mappingPath = 'user_cafe_memberships/' + current.uid;
        const firstMapping = ownerCafeId === undefined ? await tx.get(mappingPath) : undefined;
        const cafeId = ownerCafeId ?? firstMapping?.cafeId;
        const deny = () => { throw new BackendError('owner-required', 'permission-denied'); };
        if (typeof cafeId !== 'string' || !cafeId.length || cafeId.length > 128 || /[\\/\p{Cc}]/u.test(cafeId) ||
            cafeId.trim() !== cafeId || ['.', '..'].includes(cafeId)) deny();
        const cafePath = 'cafes/' + cafeId;
        const memberPath = cafePath + '/members/' + current.uid;
        const [mapping, cafe, member] = firstMapping
          ? [firstMapping, ...await tx.getMany([cafePath, memberPath])]
          : await tx.getMany([mappingPath, cafePath, memberPath]);
        if (cafe?.ownerUid !== current.uid || cafe.status !== 'active' || cafe.schemaVersion !== 1 ||
            membership.activeMembershipGeneration(mapping, member, current.uid, cafeId, cafe.ownerUid) === null) deny();
        // Use the cafe ID only as a lookup hint for the next transaction.
        // Each transaction rereads the proof. Domain reads reuse its snapshots.
        ownerCafeId = cafeId;
        const proof = new Map([[mappingPath, mapping], [cafePath, cafe], [memberPath, member]]);
        const write = operation => (...args) => {
          proof.clear();
          return operation(...args);
        };
        return callback({
          ...tx,
          create: write(tx.create),
          update: write(tx.update),
          set: write(tx.set),
          delete: write(tx.delete),
          get: async path => proof.has(path) ? proof.get(path) : tx.get(path),
          getMany: async paths => {
            if (!Array.isArray(paths) || !paths.length || paths.length > 100 ||
                new Set(paths).size !== paths.length) return tx.getMany(paths);
            const remaining = paths.filter(path => !proof.has(path));
            const values = remaining.length ? await tx.getMany(remaining) : [];
            let index = 0;
            return paths.map(path => proof.has(path) ? proof.get(path) : values[index++]);
          },
        });
      });
    }});
    const operation = enabledInventoryRoutes.includes(path)
      ? createInventoryHttp({...common, verifyIdentity: capture, store: scopedStore,
        timestamp: store.timestamp, toTimestamp: store.toTimestamp, deleteValue: store.deleteValue, enableRecipeStockOut, recipeQualification, now})
      : workspaceRoutes.includes(path)
        ? createWorkspaceHttp({...common, verifyIdentity: capture, store: scopedStore, timestamp: store.timestamp,
          ...(workspaceIdFactory === undefined ? {} : {idFactory: workspaceIdFactory})})
        : staffRoutes.includes(path)
          ? createStaffHttp({...common, verifyIdentity: capture, store: scopedStore, timestamp: store.timestamp,
            getAccount, accountTimeoutMs: identityTimeoutMs, now: () => new Date(now()), emailDispatch, onRemovalEmail})
          : menuRoutes.includes(path)
            ? createMenuHttp({...common, verifyIdentity: capture, store: scopedStore, timestamp: store.timestamp})
            : enableSavedRecipes && recipeRoutes.includes(path)
              ? createSavedRecipesHttp({...common, realWorker, verifyIdentity: capture, store: scopedStore, timestamp: store.timestamp})
            : aiOptions && enabledAiRoutes.includes(path)
              ? createAiHttp({...common, ...aiOptions, getAccount, verifyIdentity: capture, store: scopedStore})
              : createInvitationHttp({...common, ...rejoin, verifyIdentity: capture, store: scopedStore,
                now: () => new Date(now()), emailDispatch, approvedLanding: emailLanding});
    // No universal membership gate: onboarding/redemption retain their actual
    // canonical admission policies. Callable disabled flags remain untouched.
    return operation(request);
  };
  const fetch = createHttpPolicy({projectId, realWorker, publicOrigin, allowedOrigins, enableLocalFrontend, recipeQualification, maxConcurrent, admission,
    routes: [...enabledInventoryRoutes, ...invitationRoutes, ...workspaceRoutes, ...staffRoutes, ...menuRoutes,
      ...(aiOptions ? enabledAiRoutes : []), ...(enableSavedRecipes ? recipeRoutes : [])], handler});
  const landing = approvedLanding
    ? createStaffInvitationLanding(approvedLanding)
    : undefined;
  const publicPages = realWorker ? createAccountPublicPages(publicOrigin) : undefined;
  return Object.freeze({projectId, fetch: (request, deferCleanup) =>
    publicPages?.(request) ?? (landing && request.url === approvedLanding
      ? landing(request)
      : fetch(request, deferCleanup))});
}
