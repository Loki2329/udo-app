# Udo apps

Udo for Windows, Mac, Android, iPhone and iPad. Each app opens [udo.spendplane.com](https://udo.spendplane.com) in its own window, so a change to the site reaches every installed app straight away.

| Folder | What it is |
|---|---|
| `desktop/` | Windows and Mac (Electron) |
| `android/` | Android (trusted web activity: Chrome's engine, full screen) |
| `ios/` | iPhone and iPad (Swift, WKWebView). Open `ios/Udo.xcodeproj` in Xcode, or archive with `xcodebuild` |

Every push to `main` builds and publishes Windows and Android (`.github/workflows/build.yml`). Mac builds run after `MACOS_RELEASE_SIGNING_ENABLED=true` and the signing/notarization secrets are configured; see `docs/release-readiness.md`.

Udo is in private testing. Opening it needs a tester login: support@spendplane.com
