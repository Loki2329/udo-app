# Udo release readiness

## Mac distribution

The Mac job now requires Developer ID signing and Apple notarization. It skips while the repository variable `MACOS_RELEASE_SIGNING_ENABLED` is not `true`; when enabled, missing credentials fail the job. It never publishes a new ad-hoc Mac app. Windows and Android releases remain independent, and the prior Mac artifact stays attached until a signed, notarized replacement is ready.

Add these GitHub Actions secrets before enabling the Mac job:

- `MACOS_CERTIFICATE_P12_BASE64`: base64 of the Developer ID Application `.p12` certificate.
- `MACOS_CERTIFICATE_PASSWORD`: export password for the `.p12`.
- `APPLE_API_KEY_P8_BASE64`: base64 of the App Store Connect API `.p8` key.
- `APPLE_API_KEY_ID`: API key ID.
- `APPLE_API_ISSUER`: issuer ID.

Then set repository variable `MACOS_RELEASE_SIGNING_ENABLED=true`. Keep the certificate and API key out of the repository and logs. The workflow verifies the app signature and stapled notarization ticket before upload.

## Android Trusted Web Activity

The Android release job reads the SHA-256 certificate fingerprint from the signed APK, then checks the live `https://udo.spendplane.com/.well-known/assetlinks.json` statement for package `com.spendplane.udo` and the `delegate_permission/common.handle_all_urls` relation. A mismatch blocks the Android release. If the release keystore changes, update the served Asset Links file before publishing. The fingerprint check does not print or expose the keystore.

Required Android secrets remain `ANDROID_KEYSTORE_B64` and `ANDROID_KEYSTORE_PASSWORD`.

## Product and safety readiness

- Keep chat-generated cards in the chat until a person reviews the preview and sends it. Public feed sharing stays a separate user action.
- Treat feed source freshness, posting supply, reports, and moderation response time as product health signals. The current feed promise does not collect individual viewing histories.
- Keep the launch gates in Chortle's `docs/launch-readiness.md` open until a responsible person records the safety decisions and operating coverage.
- Arrange an independent cryptographer review before using audited-security claims for Secret Chats.
