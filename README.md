# Udo apps

Udo for Windows, Mac and Android. Each app opens [udo.spendplane.com](https://udo.spendplane.com) in its own window, so a change to the site reaches every installed app straight away.

| Folder | What it is |
|---|---|
| `desktop/` | Windows and Mac (Electron) |
| `android/` | Android (trusted web activity: Chrome's engine, full screen) |

Every push to `main` builds all three and publishes them under Releases (`.github/workflows/build.yml`).

Udo is in private testing. Opening it needs a tester login: support@spendplane.com
