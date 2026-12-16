'use strict';
// Offline source contract only. Runtime allow/deny cases belong in the owner's runbook.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {createHash} = require('node:crypto');
const {compose, composeCaptured} = require('../../tool/prepare_inventory_rules.cjs');
const rules = fs.readFileSync(path.join(__dirname,'../../docs/firebase/workspace.firestore.rules'),'utf8').replace(/\r\n/g,'\n');

// Project only the three inventory grants back to their pre-cutover shapes.
const baseline = rules
  .replace(/      \/\/ Inserted inside match[\s\S]*?(?=      match \/inventory\/)/, '')
  .replace(/allow get, list: if invRead\(\);/g, 'allow get, list: if isMember(cafeId);')
  .replace(/allow create, update: if invItemWrite\(itemId\);\n        allow delete: if false;/,
    'allow create, update, delete: if false;')
  .replace(/allow create: if inv(?:MovementWrite|Authorize)\([^\n]*\);\n        allow update, delete: if false;/g,
    'allow create, update, delete: if false;');

test('captured preparation reproduces the tracked inventory policy and preserves the surrounding grants', () => {
  assert.match(rules, /match \/profile_avatars\/\{uid\}/);
  assert.match(rules, /match \/\{document=\*\*\} \{ allow read, write: if false; \}/);
  const bytes = Buffer.from(baseline.replace(/\n/g, '\r\n'));
  const hash = createHash('sha256').update(bytes).digest('hex');
  assert.equal(composeCaptured(bytes, hash), rules);
  assert.throws(() => composeCaptured(bytes, 'bad'), /hash mismatch/);
  assert.throws(() => compose(rules), /Review changed inventory Rules baseline/);
  assert.throws(() => compose(baseline.replace('/inventory/{itemId}', '/changed/{itemId}')),
    /Review changed inventory Rules baseline/);
});

test('candidate inserts inventory predicates at the complete reviewed match block', () => {
  const comment = '// Example declaration:       match /inventory/{itemId} {\n';
  assert.equal(compose(comment + baseline), comment + rules);
});

test('activity source binds actor, verified email, active canonical pairs, role and expected generation', () => {
  for (const predicate of ['invAuthorized(a.generation) && invBase(a)',
    'a.actorUid == request.auth.uid','invActiveLink(mapping,uid) && invActiveLink(membership,uid)',
    'invGenerations(mapping,membership)', "generation == mapping.get('membershipGeneration',0)",
    "uid == owner ? membership.role == 'owner' : membership.role == 'staff' && invId(owner) && invOwnerLinks(owner)",
    "member.role == 'owner'", 'invActiveLink(mapping,owner) && invActiveLink(member,owner)',
    'invGenerations(mapping,member)', 'a.createdAt == request.time',
    'return signedIn() && invMember(generation) &&\n          (request.auth.token.email_verified == true ||\n           (request.auth.token.email_verified == false &&\n            get(/databases/$(database)/documents/cafes/$(cafeId)).data.ownerUid == request.auth.uid));',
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
    'i.directActivityId == id', 'invInteger(i.quantity,0)', 'i.quantity == a.previousQuantity + delta',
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

test('direct archive requires zero prior stock and restore can keep legacy stock', () => {
  const lifecycle = rules.slice(rules.indexOf('function invLifecycle('), rules.indexOf('function invExisting('));
  assert.match(lifecycle, /a\.preservedQuantity is int && a\.preservedQuantity == b\.quantity/);
  assert.match(lifecycle, /\(archive \? b\.quantity == 0 && i\.archivedBy == a\.actorUid && i\.archivedAt == request\.time :\s+!i\.keys\(\)\.hasAny\(\['archivedBy','archivedAt'\]\)\)/);
});

test('optional stock and lifecycle names are bound to the pre-write item', () => {
  assert.match(rules, /!a\.keys\(\)\.hasAny\(\['itemName'\]\) \|\|\s+\(invText\(a\.itemName,1,100\) && a\.itemName == b\.name\)/);
  const stock = rules.slice(rules.indexOf('function invStock('), rules.indexOf('function invEditChanges('));
  const lifecycle = rules.slice(rules.indexOf('function invLifecycle('), rules.indexOf('function invExisting('));
  for (const operation of [stock, lifecycle]) {
    assert.match(operation, /invAuditKeys\(a,\[[^\n]+,'itemName'\]\) &&\s+invActivityName\(a,b\)/);
  }
  assert.match(stock, /!m\.keys\(\)\.hasAny\(\['itemName'\]\)/);
});
