import { pathToFileURL } from 'node:url';

export const PACKAGE_NAME = 'com.spendplane.udo';
export const ASSET_LINKS_URL = 'https://udo.spendplane.com/.well-known/assetlinks.json';
export const APP_LINK_RELATION = 'delegate_permission/common.handle_all_urls';

export function normalizeFingerprint(value) {
  const hex = String(value || '').replace(/[^a-f0-9]/gi, '').toUpperCase();
  return /^[A-F0-9]{64}$/.test(hex) ? hex : null;
}

export function assetLinksMatch(statements, packageName, fingerprint) {
  const expected = normalizeFingerprint(fingerprint);
  if (!expected || !Array.isArray(statements)) return false;
  return statements.some((statement) => {
    const target = statement?.target;
    return target?.namespace === 'android_app'
      && target.package_name === packageName
      && Array.isArray(statement.relation)
      && statement.relation.includes(APP_LINK_RELATION)
      && Array.isArray(target.sha256_cert_fingerprints)
      && target.sha256_cert_fingerprints.some((candidate) => normalizeFingerprint(candidate) === expected);
  });
}

async function main() {
  const fingerprint = process.env.ANDROID_CERT_SHA256;
  if (!normalizeFingerprint(fingerprint)) throw new Error('ANDROID_CERT_SHA256 must come from the signed release APK');
  const url = process.env.ASSET_LINKS_URL || ASSET_LINKS_URL;
  const response = await fetch(url, { redirect: 'error', signal: AbortSignal.timeout(15_000) });
  if (!response.ok) throw new Error(`Asset Links returned HTTP ${response.status}`);
  const statements = await response.json();
  if (!assetLinksMatch(statements, PACKAGE_NAME, fingerprint)) {
    throw new Error(`Published Asset Links does not authorize ${PACKAGE_NAME} with the release APK signer`);
  }
  console.log(`Verified Android App Links for ${PACKAGE_NAME} against the release APK signer.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((error) => { console.error(error.message); process.exitCode = 1; });
}
