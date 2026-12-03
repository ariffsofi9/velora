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

test('active links and sign-in are preserved; workspace reads require verified email', () => {
  const link = between('    function link(', '    // Active-link');
  assert.equal(compact(link), compact(`function link(data, uid, cafeId) {
    return data.uid == uid && data.cafeId == cafeId &&
      data.status == 'active' && data.schemaVersion == 1;
  }`));
  assert.ok(rules.includes('function signedIn() { return request.auth != null; }'));
  assert.equal(compact(between('    function isMember(', '    function validProfileCreate(')), compact(`
    function isMember(cafeId) {
      return signedIn() && request.auth.token.email_verified == true && member(cafeId);
    }
    function isOwner(cafeId) {
      return isMember(cafeId) &&
        get(/databases/$(database)/documents/cafes/$(cafeId)).data.ownerUid == request.auth.uid;
    }`));
});

test('verified-email source contract applies equally to Owner and Staff', () => {
  const gate = compact(between('    function isMember(', '    function isOwner('));
  const match = gate.match(/^function isMember\(cafeId\) \{ return signedIn\(\) && request\.auth\.token\.email_verified == (true|false) && member\(cafeId\); \}$/);
  assert.ok(match, 'signed-in, email claim and canonical membership must all be required');
  const requiredClaim = JSON.parse(match[1]);
  // Host projection of the source claim check for an otherwise eligible member.
  // Firestore evaluation, including behavior on missing fields, is not run here.
  for (const role of ['owner', 'staff']) {
    for (const [token, expected] of [
      [{email_verified: true}, true],
      [{email_verified: false}, false],
      [{}, false],
      [{email_verified: 'true'}, false],
    ]) {
      assert.equal(token.email_verified === requiredClaim, expected,
        `${role} with token ${JSON.stringify(token)}`);
    }
  }
});

test('workspace mapping reads require verified email even for the signed-in account', () => {
  const mapping = compact(between('    match /user_cafe_memberships/{uid}', '    match /cafes/{cafeId}'));
  assert.match(mapping, /allow get: if signedIn\(\) && request\.auth\.token\.email_verified == true && \(request\.auth\.uid == uid \|\| \(isMember\(resource\.data\.cafeId\)/);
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
