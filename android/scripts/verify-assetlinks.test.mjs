import assert from 'node:assert/strict';
import test from 'node:test';
import { assetLinksMatch, normalizeFingerprint, PACKAGE_NAME, APP_LINK_RELATION } from './verify-assetlinks.mjs';

const fingerprint = '1F:2C:0A:C6:1A:E5:E8:28:F7:33:B1:52:F9:8A:17:82:D8:4F:28:B7:29:36:6C:F5:80:18:FA:C2:D5:B6:10:BD';
const statement = {
  relation: [APP_LINK_RELATION],
  target: { namespace: 'android_app', package_name: PACKAGE_NAME, sha256_cert_fingerprints: [fingerprint] },
};

test('normalizes and validates Android certificate fingerprints', () => {
  assert.equal(normalizeFingerprint(fingerprint), fingerprint.replaceAll(':', ''));
  assert.equal(normalizeFingerprint('not-a-certificate'), null);
});

test('accepts the matching package, URL relation, and APK signer', () => {
  assert.equal(assetLinksMatch([statement], PACKAGE_NAME, fingerprint.toLowerCase()), true);
});

test('rejects wrong packages, missing URL relation, and stale signing fingerprints', () => {
  assert.equal(assetLinksMatch([statement], 'com.example.other', fingerprint), false);
  assert.equal(assetLinksMatch([{ ...statement, relation: [] }], PACKAGE_NAME, fingerprint), false);
  assert.equal(assetLinksMatch([{ ...statement, target: { ...statement.target, sha256_cert_fingerprints: ['AA'.repeat(32)] } }], PACKAGE_NAME, fingerprint), false);
  assert.equal(assetLinksMatch(null, PACKAGE_NAME, fingerprint), false);
});
