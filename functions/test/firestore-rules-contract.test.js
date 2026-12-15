'use strict';

// Source-contract checks only. No Firebase SDK, network, Rules compiler or
// emulator is invoked; passing these does not establish Rules runtime behavior.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const rules = fs.readFileSync(path.resolve(__dirname,
  '../../docs/firebase/workspace.firestore.rules'), 'utf8').replace(/\r/g, '');
const compact = value => value.replace(/\s+/g, ' ').trim();
const between = (start, end) => {
  assert.ok(rules.includes(start) && rules.includes(end));
  return rules.slice(rules.indexOf(start), rules.indexOf(end));
};

test('default regression explicitly includes offline generation and Rules contract tests', () => {
  const script = require('../package.json').scripts.test;
  assert.ok(script.startsWith('node --test '));
  assert.ok(script.split(' ').includes('test/membership-generation.test.js'));
  assert.ok(script.split(' ').includes('test/firestore-rules-contract.test.js'));
  assert.ok(!script.includes('test/firestore.rules.test.js'));
  assert.ok(!script.includes('emulators'));
});

test('Rules source requires both absent fields or both matching bounded integer fields', () => {
  const source = between('    function matchingGeneration(', '    function member(');
  assert.equal(compact(source), compact(`
    function matchingGeneration(mapping, membership) {
      return (!('membershipGeneration' in mapping) &&
              !('membershipGeneration' in membership)) ||
        (('membershipGeneration' in mapping) &&
         ('membershipGeneration' in membership) &&
         mapping.membershipGeneration is int &&
         membership.membershipGeneration is int &&
         mapping.membershipGeneration >= 0 &&
         mapping.membershipGeneration <= 9007199254740991 &&
         membership.membershipGeneration >= 0 &&
         membership.membershipGeneration <= 9007199254740991 &&
         mapping.membershipGeneration == membership.membershipGeneration);
    }`));
});

test('generation checks are conjunctive with existing caller and owner authorization', () => {
  const member = compact(between('    function member(', '    function isMember('));
  assert.ok(member.includes('link(mapping, uid, cafeId) && link(membership, uid, cafeId) && matchingGeneration(mapping, membership) &&'));
  assert.ok(member.includes("cafe.status == 'active' && cafe.schemaVersion == 1"));
  assert.ok(member.includes("membership.role in ['owner', 'staff']"));
  assert.ok(member.includes("((membership.role == 'owner' && uid == owner) || (membership.role == 'staff' && uid != owner)) &&"));
  assert.ok(member.includes("link(ownerMember, owner, cafeId) && ownerMember.role == 'owner' && link(ownerMapping, owner, cafeId) && matchingGeneration(ownerMapping, ownerMember);"));
  assert.ok(!member.includes('|| matchingGeneration'));
});

test('workspace reads require signed-in canonical membership and Staff email verification', () => {
  const link = between('    function link(', '    // Active-link');
  assert.equal(compact(link), compact(`function link(data, uid, cafeId) {
    return data.uid == uid && data.cafeId == cafeId &&
      data.status == 'active' && data.schemaVersion == 1;
  }`));
  assert.ok(rules.includes('function signedIn() { return request.auth != null; }'));
  assert.equal(compact(between('    function isMember(', '    function validProfileCreate(')), compact(`
    function isMember(cafeId) {
      return signedIn() && member(cafeId) &&
        (request.auth.token.email_verified == true ||
         (request.auth.token.email_verified == false &&
          get(/databases/$(database)/documents/cafes/$(cafeId)).data.ownerUid == request.auth.uid));
    }
    function isOwner(cafeId) {
      return isMember(cafeId) &&
        get(/databases/$(database)/documents/cafes/$(cafeId)).data.ownerUid == request.auth.uid;
    }`));
});

test('only canonical ownership bypasses the workspace email verification check', () => {
  const gate = compact(between('    function isMember(', '    function isOwner('));
  assert.match(gate, /signedIn\(\) && member\(cafeId\) && \(request\.auth\.token\.email_verified == true \|\| \(request\.auth\.token\.email_verified == false && get\(\/databases\/\$\(database\)\/documents\/cafes\/\$\(cafeId\)\)\.data\.ownerUid == request\.auth\.uid\)\)/);
});

test('mapping reads allow absent self-mappings for provisioning and restrict existing unverified mappings to Owners', () => {
  const mapping = compact(between('    match /user_cafe_memberships/{uid}', '    match /cafes/{cafeId}'));
  assert.match(mapping, /request\.auth\.uid == uid && \(request\.auth\.token\.email_verified == true \|\| !exists\(\/databases\/\$\(database\)\/documents\/user_cafe_memberships\/\$\(uid\)\) \|\| \(isMember\(resource\.data\.cafeId\) && .*ownerUid == uid\)\)/);
  assert.match(mapping, /isMember\(resource\.data\.cafeId\) && .*ownerUid == uid/);
  assert.match(mapping, /allow list, write: if false;/);
});

test('client workspace bootstrap remains denied and signup retains self-profile access', () => {
  const memberships = compact(between('    match /user_cafe_memberships/{uid}', '      // Inserted inside match'));
  assert.doesNotMatch(memberships, /allow (create|update|delete):/);
  assert.match(memberships, /allow list, write: if false;.*allow list, write: if false;.*allow write: if false;/);
  assert.doesNotMatch(rules, /ownerBootstrap/);

  const profile = compact(between('    match /users/{uid}', '    match /user_cafe_memberships/{uid}'));
  assert.match(profile, /allow get: if signedIn\(\) && request\.auth\.uid == uid;/);
  assert.match(profile, /allow create: if validProfileCreate\(uid\);/);
  const create = compact(between('    function validProfileCreate(', '    function validProfileUpdate('));
  assert.match(create, /return signedIn\(\) && request\.auth\.uid == uid &&/);
  assert.doesNotMatch(create, /email_verified/);
});

test('retired Menu collections have no explicit client grants', () => {
  assert.doesNotMatch(rules, /match\s+\/menu_items\//);
  assert.doesNotMatch(rules, /match\s+\/menu_requests\//);
  assert.match(rules, /match \/\{document=\*\*\} \{ allow read, write: if false; \}/);
});
