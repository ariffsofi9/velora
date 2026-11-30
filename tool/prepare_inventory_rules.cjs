'use strict';

// Produce a separate, inventory-only candidate. The ordinary deploy configuration
// stays bound to the reviewed baseline until the owner performs cutover.
const fs = require('node:fs');
const path = require('node:path');
const {createHash} = require('node:crypto');
const root = path.resolve(__dirname, '..');
const baseline = 'docs/firebase/workspace.firestore.rules';
const fragment = 'docs/firebase/inventory-write.rules';
const read = file => fs.readFileSync(path.join(root, file), 'utf8').replace(/\r\n/g, '\n');

function composeCaptured(source, expectedHash) {
  const hash = createHash('sha256').update(source).digest('hex');
  if (hash !== expectedHash?.toLowerCase()) throw Error('Captured Rules hash mismatch');
  return compose(new TextDecoder('utf-8', {fatal: true}).decode(source).replace(/\r\n/g, '\n'));
}

function compose(source = read(baseline), predicates = read(fragment)) {
  const grants = {
    'inventory/{itemId}': 'allow create, update: if invItemWrite(itemId);\n        allow delete: if false;',
    'inventory_movements/{movementId}': 'allow create: if invMovementWrite(movementId);\n        allow update, delete: if false;',
    'activities/{activityId}': 'allow create: if invAuthorize(request.resource.data,activityId);\n        allow update, delete: if false;',
  };
  for (const [target, grant] of Object.entries(grants)) {
    const header = '      match /' + target + ' {\n        allow get, list: if isMember(cafeId);\n        ';
    const original = header + 'allow create, update, delete: if false;\n      }';
    if (source.split(original).length !== 2) throw Error('Review changed inventory Rules baseline: ' + target);
    const declarations = target === 'inventory/{itemId}'
      ? predicates.trimEnd().split('\n').map(line => '      ' + line).join('\n') + '\n'
      : '';
    const verifiedHeader = header.replace('if isMember(cafeId);', 'if invRead();');
    source = source.replace(original, () => declarations + verifiedHeader + grant + '\n      }');
  }
  return source;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const captured = args.length === 2 && args[0] === '--captured-baseline';
  if (args.length && !captured) throw Error('Usage: node tool/prepare_inventory_rules.cjs [--captured-baseline SHA256]');
  const candidate = captured
    ? composeCaptured(fs.readFileSync(path.join(root, '.dart_tool/real-baseline/deployed-firestore.rules')), args[1])
    : compose();
  const dir = path.join(root, '.dart_tool', captured ? 'inventory-membership-final' : 'inventory-membership-draft');
  fs.mkdirSync(dir, {recursive:true});
  fs.writeFileSync(path.join(dir, 'firestore.rules'), candidate);
  if (!captured) {
    fs.writeFileSync(path.join(dir, 'firebase.json'), JSON.stringify({firestore:{rules:'firestore.rules'}}, null, 2) + '\n');
  }
}
module.exports = {compose, composeCaptured};
