'use strict';

function isUdoUrl(target, origin) {
  try { return new URL(String(target)).origin === origin; } catch { return false; }
}

function isExternalUrl(target) {
  return /^(?:https:|mailto:)/i.test(String(target || ''));
}

// Google signs people in only in a normal browser. This page lets them allow the app from there.
function opensInBrowser(target) {
  try { return new URL(String(target)).pathname === '/signin/device/'; } catch { return false; }
}

module.exports = { isUdoUrl, isExternalUrl, opensInBrowser };
