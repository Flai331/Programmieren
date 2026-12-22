// Windows-App: Fenster um die Web-App (web/), Daten bleiben im App-Profil (IndexedDB).
// Selbst-Update über electron-updater aus dem GitHub-Release "filament-manager" (latest.yml).
const { app, BrowserWindow, ipcMain, protocol, net, shell, Menu, dialog } = require('electron');
const path = require('path');
const fs = require('fs');
const { pathToFileURL } = require('url');

const SMOKE = process.argv.includes('--smoke-test');
const SCHEME = 'app';
const START = `${SCHEME}://filament/index.html`;

// Eigenes, sicheres Schema: IndexedDB, fetch und Kamera funktionieren wie auf einer https-Seite.
protocol.registerSchemesAsPrivileged([
  { scheme: SCHEME, privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true, stream: true } },
]);

let win = null;
let updater = null;

function versionInfo() {
  const v = app.getVersion(); // 1.0.<Build-Nummer>
  const code = Number(v.split('.').pop()) || 0;
  // FM_UPDATE_URL: nur für Tests (lokaler Update-Server statt GitHub-Release)
  return { code, name: v, tag: 'filament-manager', enabled: !!process.env.FM_UPDATE_URL || (app.isPackaged && code > 0) };
}

function send(state) {
  if (win && !win.isDestroyed()) win.webContents.send('fm-update', state);
}

function getUpdater() {
  if (updater) return updater;
  const { autoUpdater } = require('electron-updater');
  autoUpdater.autoDownload = false;
  autoUpdater.autoInstallOnAppQuit = false;
  if (process.env.FM_UPDATE_URL) {
    autoUpdater.forceDevUpdateConfig = true;
    autoUpdater.setFeedURL({ provider: 'generic', url: process.env.FM_UPDATE_URL });
  }
  const codeOf = (v) => Number(String(v || '').split('.').pop()) || 0;
  autoUpdater.on('update-available', (i) => send({ state: 'available', code: codeOf(i.version), name: i.version }));
  autoUpdater.on('update-not-available', (i) => send({ state: 'none', code: codeOf(i && i.version), name: i && i.version }));
  autoUpdater.on('download-progress', (p) => send({ state: 'progress', pct: Math.round(p.percent || 0) }));
  autoUpdater.on('update-downloaded', (i) => send({ state: 'ready', code: codeOf(i.version), pct: 100 }));
  autoUpdater.on('error', (e) => send({ state: 'error', msg: String((e && e.message) || e).slice(0, 200) }));
  updater = autoUpdater;
  return updater;
}

// Windows/Electron: nach confirm()/alert() bekommen Eingabefelder sonst keine Tastatur mehr,
// bis man das Fenster minimiert. Deshalb eigener Dialog und danach den Fokus neu setzen.
function refocus() {
  if (!win || win.isDestroyed()) return;
  win.blur();
  win.focus();
  win.webContents.focus();
}
ipcMain.on('fm-dialog', (e, { kind, msg } = {}) => {
  let result = false;
  try {
    const ask = kind === 'confirm';
    const i = dialog.showMessageBoxSync(win, {
      type: ask ? 'question' : 'info', message: String(msg || ''),
      buttons: ask ? ['OK', 'Abbrechen'] : ['OK'], defaultId: 0, cancelId: ask ? 1 : 0, noLink: true,
    });
    result = ask && i === 0;
    refocus();
  } catch (err) {
    console.error('fm-dialog', err);
  } finally {
    e.returnValue = result;
  }
});

ipcMain.on('fm-version', (e) => { e.returnValue = JSON.stringify(versionInfo()); });
ipcMain.on('fm-update-check', () => {
  if (!versionInfo().enabled) return send({ state: 'none' });
  getUpdater().checkForUpdates().catch(() => send({ state: 'none' }));
});
ipcMain.on('fm-update-download', () => {
  getUpdater().downloadUpdate().catch((e) => send({ state: 'error', msg: String(e && e.message || e).slice(0, 200) }));
});
// Anhänge im Standard-Programm öffnen – nur harmlose Dateitypen (keine Programme/Skripte aus Kundendateien)
const OPEN_OK = /\.(jpe?g|png|gif|webp|bmp|heic|pdf|stl|3mf|obj|step|stp|gcode|txt|csv|json|svg)$/i;
ipcMain.on('fm-open-file', async (_e, { name, b64 } = {}) => {
  try {
    let safe = String(name || 'datei').replace(/[\\/:*?"<>|\x00-\x1f]/g, '_').slice(0, 120).trim() || 'datei';
    if (!OPEN_OK.test(safe)) {
      dialog.showMessageBox(win, { type: 'info', message: 'Dieser Dateityp wird aus Sicherheitsgründen nicht direkt geöffnet. Bitte über den Datei-Link speichern.' });
      return;
    }
    const dir = path.join(app.getPath('temp'), 'filament-manager');
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, safe);
    fs.writeFileSync(file, Buffer.from(String(b64 || ''), 'base64'));
    const err = await shell.openPath(file);
    if (err) dialog.showMessageBox(win, { type: 'warning', message: 'Öffnen fehlgeschlagen: ' + err });
  } catch (e) {
    console.error('fm-open-file', e);
  }
});
// Browser für Modellseiten (MakerWorld, Printables, Thingiverse …): eigenes Fenster mit dauerhafter Anmeldung.
// Downloads werden abgefangen und wie eine geteilte Datei an die Web-App gegeben (ist ein Auftrag offen → direkt hinein).
const MODEL_MAX = 80 * 1024 * 1024;
let modelWin = null;
ipcMain.on('fm-open-browser', (_e, url) => {
  if (!/^https?:\/\//i.test(String(url || ''))) return;
  if (modelWin && !modelWin.isDestroyed()) { modelWin.__startUrl = url; modelWin.loadURL(url); modelWin.focus(); return; }
  modelWin = new BrowserWindow({
    width: 1100, height: 850, parent: win || undefined, title: 'Modell herunterladen',
    icon: path.join(__dirname, 'build', 'icon.png'), autoHideMenuBar: true,
    webPreferences: { partition: 'persist:modelle', contextIsolation: true, nodeIntegration: false, sandbox: true },
  });
  const wc = modelWin.webContents;
  // neue Fenster/Tabs der Seite im selben Fenster öffnen; Slicer-Links (bambustudio://) gehen hier nicht
  wc.setWindowOpenHandler(({ url: u }) => {
    if (/^https?:/i.test(u)) wc.loadURL(u);
    return { action: 'deny' };
  });
  wc.on('will-navigate', (e, u) => {
    if (!/^https?:/i.test(u)) {
      e.preventDefault();
      dialog.showMessageBox(modelWin, { type: 'info', message: 'Bitte „Herunterladen“ (3MF/STL) wählen – „In Bambu Studio öffnen“ geht hier nicht.' });
    }
  });
  const ses = wc.session;
  if (!ses.__fmDownload) {
    ses.__fmDownload = true;
    ses.on('will-download', (_ev, item) => {
      const name = String(item.getFilename() || 'Modell').replace(/[\\/:*?"<>|\x00-\x1f]/g, '_').slice(0, 120) || 'Modell';
      const dir = path.join(app.getPath('temp'), 'filament-manager', 'downloads');
      fs.mkdirSync(dir, { recursive: true });
      const file = path.join(dir, `${Date.now()}-${name}`);
      item.setSavePath(file);
      if (modelWin && !modelWin.isDestroyed()) modelWin.setTitle(`Lade ${name} …`);
      item.on('updated', () => {
        if (item.getReceivedBytes() > MODEL_MAX) item.cancel();
        else if (modelWin && !modelWin.isDestroyed()) modelWin.setTitle(`Lade ${name} … ${Math.round(item.getReceivedBytes() / 1048576)} MB`);
      });
      item.once('done', (_e2, state) => {
        try {
          if (state !== 'completed') {
            if (modelWin && !modelWin.isDestroyed()) dialog.showMessageBox(modelWin, { type: 'warning', message: state === 'cancelled' && item.getReceivedBytes() > MODEL_MAX ? 'Datei über 80 MB – bitte kleinere Datei wählen.' : 'Download fehlgeschlagen.' });
            return;
          }
          const data = fs.readFileSync(file).toString('base64');
          if (win && !win.isDestroyed()) {
            win.webContents.send('fm-shared', { files: [{ name, type: item.getMimeType() || '', data }], text: modelWin && !modelWin.isDestroyed() ? modelWin.__startUrl || '' : '' });
            win.focus();
          }
          if (modelWin && !modelWin.isDestroyed()) modelWin.close();
        } catch (err) {
          console.error('fm-download', err);
        } finally {
          fs.rm(file, { force: true }, () => {});
        }
      });
    });
  }
  modelWin.__startUrl = url;
  modelWin.on('closed', () => { modelWin = null; refocus(); });
  modelWin.loadURL(url);
});

// Webseite für die Web-App laden (z. B. Herstellerseite hinter einem QR-Code): nur Text/HTML, mit Zeit- und Größengrenze.
// net.request statt net.fetch: bei net.fetch ist response.url laut Electron-Doku falsch, die End-URL nach Weiterleitungen fehlte.
const PAGE_MAX = 3 * 1024 * 1024;
const PAGE_TIMEOUT = 15000;
function loadPage(start) {
  return new Promise((resolve) => {
    let current = String(start || '');
    let req = null;
    let timer = null;
    let done = false;
    const finish = (result) => {
      if (done) return;
      done = true;
      clearTimeout(timer);
      resolve({ url: current, ...result });
    };
    const fail = (error) => {
      finish({ ok: false, error });
      if (req) req.abort();
    };
    const isWeb = (u) => { try { return /^https?:$/.test(new URL(u).protocol); } catch { return false; } };
    if (!isWeb(current)) return fail('Ungültige Adresse – nur http und https sind möglich.');
    try {
      req = net.request({ url: current, redirect: 'manual' });
      timer = setTimeout(() => fail('Zeitüberschreitung – die Seite hat nicht innerhalb von 15 Sekunden geantwortet.'), PAGE_TIMEOUT);
      req.on('redirect', (_status, _method, next) => {
        if (!isWeb(next)) return fail('Die Seite leitet auf eine nicht erlaubte Adresse weiter.');
        current = next;
        req.followRedirect();
      });
      req.on('error', () => fail('Die Seite ist nicht erreichbar.'));
      req.on('response', (res) => {
        res.on('error', () => fail('Die Übertragung der Seite ist fehlgeschlagen.'));
        res.on('aborted', () => fail('Die Übertragung der Seite wurde abgebrochen.'));
        if (res.statusCode < 200 || res.statusCode > 299) return fail(`Die Seite meldet einen Fehler (HTTP ${res.statusCode}).`);
        const type = String([].concat(res.headers['content-type'] || '')[0] || '');
        if (!/^\s*(text\/|application\/xhtml\+xml)/i.test(type)) return fail('Die Adresse liefert keine Text- oder HTML-Seite.');
        const chunks = [];
        let size = 0;
        res.on('data', (chunk) => {
          if (done) return;
          size += chunk.length;
          if (size > PAGE_MAX) return fail('Die Seite ist größer als 3 MB.');
          chunks.push(chunk);
        });
        res.on('end', () => {
          const charset = (/charset\s*=\s*["']?([^"';\s]+)/i.exec(type) || [])[1];
          let decoder;
          try { decoder = new TextDecoder(charset || 'utf-8'); } catch { decoder = new TextDecoder('utf-8'); }
          finish({ ok: true, html: decoder.decode(Buffer.concat(chunks)) });
        });
      });
      req.end();
    } catch (err) {
      console.error('fm-fetch-page', err);
      fail('Die Seite ist nicht erreichbar.');
    }
  });
}
ipcMain.on('fm-fetch-page', async (_e, { id, url } = {}) => {
  const result = await loadPage(url);
  if (win && !win.isDestroyed()) win.webContents.send('fm-page', { id, ...result });
});

ipcMain.on('fm-update-install', () => {
  setImmediate(() => getUpdater().quitAndInstall(true, true));
});

function createWindow() {
  win = new BrowserWindow({
    width: 1200,
    height: 850,
    minWidth: 380,
    minHeight: 500,
    title: 'Filament-Manager',
    icon: path.join(__dirname, 'build', 'icon.png'),
    show: !SMOKE,
    backgroundColor: '#f4f6f8',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
    },
  });

  // Externe Links (MakerWorld, Printables, mailto: …) im Standard-Browser öffnen
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (!url.startsWith(`${SCHEME}://`)) shell.openExternal(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    if (!url.startsWith(`${SCHEME}://`)) { e.preventDefault(); shell.openExternal(url); }
  });

  win.webContents.on('console-message', (_e, level, message) => {
    if (SMOKE) {
      console.log(`[web] ${message}`);
      if (level >= 3) { console.error('JS-Fehler beim Start'); app.exit(1); }
      if (message.includes('Filament-Manager bereit')) app.exit(0);
    }
  });

  win.loadURL(START);
}

app.whenReady().then(() => {
  const root = path.join(__dirname, 'web');
  protocol.handle(SCHEME, (req) => {
    const { pathname } = new URL(req.url);
    const file = path.normalize(path.join(root, decodeURIComponent(pathname)));
    if (!file.startsWith(root)) return new Response('Nicht erlaubt', { status: 403 });
    return net.fetch(pathToFileURL(file).toString());
  });
  Menu.setApplicationMenu(null);
  createWindow();
  if (SMOKE) setTimeout(() => { console.error('Zeitüberschreitung beim Start'); app.exit(2); }, 45000);
});

app.on('window-all-closed', () => app.quit());

// Nur eine Instanz: zweiter Start holt das vorhandene Fenster nach vorn
if (!app.requestSingleInstanceLock()) app.quit();
else app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
