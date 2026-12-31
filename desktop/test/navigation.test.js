'use strict';
const assert = require('node:assert/strict');
const test = require('node:test');
const { isUdoUrl, isExternalUrl, opensInBrowser } = require('../navigation');

const origin = 'https://udo.spendplane.com';

test('Udo navigation accepts only the configured web origin', () => {
  assert.equal(isUdoUrl(origin, origin), true);
  assert.equal(isUdoUrl(`${origin}/chat/room?id=1`, origin), true);
  assert.equal(isUdoUrl('https://udo.spendplane.com.evil.test/', origin), false);
  assert.equal(isUdoUrl('https://evil.test/udo.spendplane.com', origin), false);
  assert.equal(isUdoUrl('http://udo.spendplane.com/', origin), false);
  assert.equal(isUdoUrl('file:///tmp/other.html', origin), false);
  assert.equal(isUdoUrl('javascript:alert(1)', origin), false);
  assert.equal(isUdoUrl('not a URL', origin), false);
});

test('only safe external schemes are handed to the system browser', () => {
  assert.equal(isExternalUrl('https://example.test/'), true);
  assert.equal(isExternalUrl('mailto:support@spendplane.com'), true);
  assert.equal(isExternalUrl('http://example.test/'), false);
  assert.equal(isExternalUrl('file:///tmp/other.html'), false);
  assert.equal(isExternalUrl('javascript:alert(1)'), false);
  assert.equal(isExternalUrl('data:text/html,hello'), false);
});

test('Google sign-in continues in the normal browser', () => {
  assert.equal(opensInBrowser(`${origin}/signin/device/#token`), true);
  assert.equal(opensInBrowser(`${origin}/signin/`), false);
  assert.equal(opensInBrowser(`${origin}/chat/`), false);
});
