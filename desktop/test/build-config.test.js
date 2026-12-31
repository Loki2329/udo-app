'use strict';
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const config = JSON.parse(readFileSync(path.join(__dirname, '..', 'package.json'), 'utf8'));

test('desktop packages the navigation policy used at runtime', () => {
  assert.ok(config.build.files.includes('navigation.js'));
});

test('Mac distribution requires hardened signing and notarization', () => {
  assert.equal(config.build.mac.hardenedRuntime, true);
  assert.equal(config.build.mac.notarize, true);
  assert.equal(config.build.mac.forceCodeSigning, true);
  assert.equal(config.build.mac.identity, undefined, 'CI must use its supplied Developer ID certificate');
});
