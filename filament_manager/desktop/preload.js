// Brücke zwischen Web-App und Windows-App (gleiche Namen wie AndroidBridge in der Android-App).
const { contextBridge, ipcRenderer } = require('electron');

ipcRenderer.on('fm-update', (_e, state) => {
  window.postMessage({ type: 'fm-update', state }, '*');
});
// Download aus dem Modell-Browser → Web-App (wie „Teilen“)
ipcRenderer.on('fm-shared', (_e, payload) => {
  window.postMessage({ type: 'fm-shared', payload }, '*');
});

// Geladene Webseite → Web-App (Antwort auf fetchPage)
ipcRenderer.on('fm-page', (_e, payload) => {
  window.postMessage({ type: 'fm-page', payload }, '*');
});

contextBridge.exposeInMainWorld('DesktopBridge', {
  appVersion: () => ipcRenderer.sendSync('fm-version'),
  updateCheck: () => ipcRenderer.send('fm-update-check'),
  updateDownload: () => ipcRenderer.send('fm-update-download'),
  updateCanInstall: () => true,
  updateInstall: () => { ipcRenderer.send('fm-update-install'); return 'installer'; },
  // Datei im Standard-Programm öffnen (Fotos-App zum Zoomen, PDF, Slicer …)
  openFile: (name, mime, b64) => ipcRenderer.send('fm-open-file', { name, mime, b64 }),
  // Modellseite (MakerWorld, Printables …) im eigenen Fenster öffnen; Downloads kommen in den offenen Auftrag
  // Rückfragen über Electron statt window.confirm/alert (sonst verlieren Eingabefelder den Fokus)
  confirm: (msg) => ipcRenderer.sendSync('fm-dialog', { kind: 'confirm', msg: String(msg ?? '') }),
  alert: (msg) => { ipcRenderer.sendSync('fm-dialog', { kind: 'alert', msg: String(msg ?? '') }); },
  openModelBrowser: (url) => ipcRenderer.send('fm-open-browser', String(url || '')),
  // Webseite als Text laden (ohne CORS-Grenzen); Antwort kommt als Nachricht fm-page mit derselben id
  fetchPage: (id, url) => ipcRenderer.send('fm-fetch-page', { id, url: String(url || '') }),
});
