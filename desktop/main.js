// Udo for Windows and Mac: one window that shows udo.spendplane.com. Everything people see comes from the site,
// so a change there reaches every installed app at once. This file only does what a website can't.
const { app, BrowserWindow, Menu, ipcMain, safeStorage, session, shell, systemPreferences } = require('electron');
const fs = require('node:fs');
const path = require('node:path');

const HOME = process.env.UDO_URL || 'https://udo.spendplane.com/feed/';
const ORIGIN = new URL(HOME).origin;
const isUdo = (u) => { try { return new URL(u).origin === ORIGIN; } catch { return false; } };
const outside = (u) => { if (/^(https:|mailto:)/i.test(u)) shell.openExternal(u); };

let win = null;
const file = (name) => path.join(app.getPath('userData'), name);
const read = (name) => { try { return fs.readFileSync(file(name)); } catch { return null; } };

if (!app.requestSingleInstanceLock()) app.quit();
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });

function open() {
  let size = {};
  try { size = JSON.parse(read('window.json')); } catch {}
  win = new BrowserWindow({
    width: size?.width || 1180, height: size?.height || 820, minWidth: 360, minHeight: 560,
    title: 'Udo', backgroundColor: '#f6f3ec', autoHideMenuBar: true,
    webPreferences: { contextIsolation: true, sandbox: true, nodeIntegration: false, spellcheck: true },
  });
  win.on('close', () => { try { fs.writeFileSync(file('window.json'), JSON.stringify(win.getNormalBounds())); } catch {} });
  win.on('closed', () => { win = null; });
  win.webContents.on('did-fail-load', (_e, code, _d, url, main) => {
    if (main && code !== -3 && isUdo(url)) win.loadFile(path.join(__dirname, 'offline.html'), { query: { to: url } }); // -3: cancelled on purpose
  });
  win.loadURL(HOME);
}

// Udo stays in the window; every other link opens in the normal browser.
app.on('web-contents-created', (_e, contents) => {
  contents.setWindowOpenHandler(({ url }) => { if (isUdo(url)) win?.loadURL(url); else outside(url); return { action: 'deny' }; });
  contents.on('will-navigate', (e, url) => {
    if (isUdo(url) || url.startsWith('file:') && contents.getURL().startsWith('file:')) return;
    e.preventDefault(); outside(url);
  });
  contents.on('will-attach-webview', (e) => e.preventDefault());
});

// Private testing: the site asks for a tester login. It is kept encrypted by the system's own key store.
let tried = false;
app.on('login', async (e, contents, details, info, reply) => {
  if (info.isProxy || !isUdo(details.url)) return;
  e.preventDefault();
  const saved = read('login');
  if (saved && !tried && safeStorage.isEncryptionAvailable()) {
    tried = true;
    try { const { user, pass } = JSON.parse(safeStorage.decryptString(saved)); reply(user, pass); return; } catch {}
  }
  const got = await askLogin(tried);
  if (!got) { reply(); app.quit(); return; }
  tried = true;
  if (safeStorage.isEncryptionAvailable()) try { fs.writeFileSync(file('login'), safeStorage.encryptString(JSON.stringify(got)), { mode: 0o600 }); } catch {}
  reply(got.user, got.pass);
});
let asking = null;
function askLogin(wrong) {
  asking ??= new Promise((resolve) => {
    const box = new BrowserWindow({
      parent: win || undefined, modal: Boolean(win) && process.platform !== 'darwin', width: 380, height: 480, useContentSize: true, resizable: false, minimizable: false,
      title: 'Udo', backgroundColor: '#f6f3ec', autoHideMenuBar: true,
      webPreferences: { preload: path.join(__dirname, 'login-preload.js'), contextIsolation: true, sandbox: true },
    });
    let answer = null;
    const got = (e, v) => { if (e.sender !== box.webContents) return; answer = { user: String(v?.user || '').trim(), pass: String(v?.pass || '') }; box.close(); };
    ipcMain.on('login', got);
    box.on('closed', () => { ipcMain.off('login', got); asking = null; resolve(answer); });
    box.loadFile(path.join(__dirname, 'login.html'), { query: wrong ? { wrong: '1' } : {} });
  });
  return asking;
}

app.whenReady().then(() => {
  const ALLOWED = new Set(['media', 'notifications', 'fullscreen', 'clipboard-sanitized-write', 'speaker-selection']);
  const ses = session.defaultSession;
  ses.setPermissionRequestHandler(async (contents, what, done, details) => {
    if (!isUdo(details.requestingUrl || contents.getURL()) || !ALLOWED.has(what)) return done(false);
    if (what === 'media' && process.platform === 'darwin') {
      for (const t of details.mediaTypes || []) if (!await systemPreferences.askForMediaAccess(t === 'video' ? 'camera' : 'microphone')) return done(false);
    }
    done(true);
  });
  ses.setPermissionCheckHandler((_c, what, origin) => isUdo(origin) && ALLOWED.has(what));
  app.setAppUserModelId('com.spendplane.udo');
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    ...(process.platform === 'darwin' ? [{ role: 'appMenu' }] : []),
    { role: 'editMenu' },
    { label: 'View', submenu: [
      { label: 'Feed', accelerator: 'CmdOrCtrl+1', click: () => win?.loadURL(`${ORIGIN}/feed/`) },
      { label: 'Chats', accelerator: 'CmdOrCtrl+2', click: () => win?.loadURL(`${ORIGIN}/chat/`) },
      { type: 'separator' }, { role: 'reload' }, { role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' }, { role: 'togglefullscreen' }] },
    { role: 'windowMenu' },
  ]));
  open();
  app.on('activate', () => { if (!win) open(); });
  // The app itself rarely changes. Windows updates on its own; the Mac needs an Apple-signed build for that.
  if (app.isPackaged && process.platform === 'win32') require('electron-updater').autoUpdater.checkForUpdatesAndNotify().catch(() => {});
});
app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
