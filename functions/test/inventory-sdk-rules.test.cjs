'use strict';
// Offline source contract only. Runtime allow/deny cases belong in the owner's runbook.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {createHash} = require('node:crypto');
const {compose, composeCaptured} = require('../../tool/prepare_inventory_rules.cjs');
const baseline = fs.readFileSync(path.join(__dirname,'../../docs/firebase/workspace.firestore.rules'),'utf8').replace(/\r\n/g,'\n');
const rules = compose();

test('captured preparation preserves policy outside the three inventory grants', () => {
  const deployed = baseline.replace(/    \/\/ S2 LOCAL DRAFT:[\s\S]*?(?=    function validProfileCreate)/, '')
    .replace(/    function isMember\(cafeId\) \{[\s\S]*?\n    \}/,
      '    function isMember(cafeId) { return signedIn() && member(cafeId); }')
    .replace(/      allow create: if signedIn\(\)[^\n]*ownerBootstrap\([^\n]*\);\n/g, '')
    .replace(/      allow create: if signedIn\(\) && request.auth.uid == uid &&\n        ownerBootstrap\(request.resource.data.cafeId\);\n/, '');
  const bytes = Buffer.from(deployed.replace(/\n/g, '\r\n'));
  const hash = createHash('sha256').update(bytes).digest('hex');
  const candidate = composeCaptured(bytes, hash);
  assert.throws(() => composeCaptured(bytes, 'bad'), /hash mismatch/);
  assert.ok(candidate.includes('function isMember(cafeId) { return signedIn() && member(cafeId); }'));
  assert.doesNotMatch(candidate, /ownerBootstrap/);
  const restored = candidate
    .replace(/      \/\/ Inserted inside match[\s\S]*?(?=      match \/inventory\/)/, '')
    .replace(/allow get, list: if invRead\(\);/g, 'allow get, list: if isMember(cafeId);')
    .replace(/allow create, update: if invItemWrite\(itemId\);\n        allow delete: if false;/,
      'allow create, update, delete: if false;')
    .replace(/allow create: if inv(?:MovementWrite|Authorize)\([^\n]*\);\n        allow update, delete: if false;/g,
      'allow create, update, delete: if false;');
  assert.equal(restored, deployed);
});

test('candidate changes only the three inventory read and write blocks', () => {
  const grants = source => source.match(/^\s*allow [^\n]+/gm).map(line => line.trim());
  const old = grants(baseline);
  const added = grants(rules);
  for (const rule of old) {
    const i = added.indexOf(rule);
    if (i >= 0) added.splice(i, 1);
    else assert.ok(['allow create, update, delete: if false;',
      'allow get, list: if isMember(cafeId);'].includes(rule), rule);
  }
  assert.deepEqual(added, [
    'allow get, list: if invRead();',
    'allow create, update: if invItemWrite(itemId);', 'allow delete: if false;',
    'allow get, list: if invRead();',
    'allow create: if invMovementWrite(movementId);', 'allow update, delete: if false;',
    'allow get, list: if invRead();',
    'allow create: if invAuthorize(request.resource.data,activityId);', 'allow update, delete: if false;',
  ]);
  assert.ok(rules.includes('match /{document=**} { allow read, write: if false; }'));
  assert.throws(()=>compose(baseline.replace('/inventory/{itemId}', '/changed/{itemId}')));
});
test('candidate inserts inventory predicates at the complete reviewed match block', () => {
  const comment = '// Example declaration:       match /inventory/{itemId} {\n';
  const candidate = compose(comment + baseline);
  assert.ok(candidate.startsWith(comment));
  assert.equal(candidate.slice(comment.length), rules);
});
test('activity source binds actor, verified email, active canonical pairs, role and expected generation', () => {
  for (const predicate of ['invAuthorized(a.generation) && invBase(a)',
    'a.actorUid == request.auth.uid','invActiveLink(mapping,uid) && invActiveLink(membership,uid)',
    'invGenerations(mapping,membership)', "generation == mapping.get('membershipGeneration',0)",
    "uid == owner ? membership.role == 'owner' : membership.role == 'staff' && invId(owner) && invOwnerLinks(owner)",
    "member.role == 'owner'", 'invActiveLink(mapping,owner) && invActiveLink(member,owner)',
    'invGenerations(mapping,member)', 'a.createdAt == request.time',
    'request.auth.token.email_verified == true && invMember(generation)',
    'function invRead() { return invAuthorized(null); }']) assert.ok(rules.includes(predicate),predicate);
});
test('Add validates metadata once and binds exact item and movement shapes', () => {
  const create = rules.slice(rules.indexOf('function invCreate('), rules.indexOf('function invAdvance('));
  for (const predicate of ['invValidMetadata(metadata)', 'i.diff(metadata).affectedKeys().hasOnly',
    'i.quantity is int && i.quantity == a.quantity', 'm.schemaVersion is int && m.quantity is int && m == {',
    "'createdAt': a.createdAt", "'type': 'initial_stock'", "'quantity': a.quantity, 'unit': a.unit"]) {
    assert.ok(create.includes(predicate), predicate);
  }
});
test('companion grants require a new same-item activity, and the activity validates final documents', () => {
  for (const predicate of ['!exists(invActivity(id)) && getAfter(invActivity(id)).data.itemId == itemId',
    '!exists(invItem(a.itemId)) && !exists(path)', 'let m = getAfter(path).data',
    'invExisting(a,id,getAfter(invItem(a.itemId)).data)', 'let b = get(invItem(a.itemId)).data',
    'i.directActivityId == id', 'invInteger(i.quantity,0)', 'i.quantity == b.quantity + delta',
    'i.version == a.fromVersion + 1', 'a.fromVersion == version', "!m.keys().hasAny(['operationKey','generation'])", 'changed.intersection(editable)',
    "i == b && a.resultVersion is int && a.resultVersion == a.fromVersion", "a.preservedQuantity == b.quantity",
    "a.fromState == (archive ? 'active' : 'archived')", 'm.diff(a).affectedKeys().hasOnly']) assert.ok(rules.includes(predicate), predicate);
});
test('no-op edit binds receipt metadata and skips the changed-item validator', () => {
  const edit = rules.slice(rules.indexOf('function invEdit('), rules.indexOf('function invLifecycle('));
  assert.match(edit, /invMetadataMatches\(a\.metadata,i\)/);
  assert.match(edit, /a\.changedFields == \[\]/);
  assert.match(edit, /i == b && a\.resultVersion is int && a\.resultVersion == a\.fromVersion : invEditChanges\(a,id,b,i\)/);
});
