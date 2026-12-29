// Teknik Servis masaüstü uygulaması: Flask sunucusunu arka planda başlatır ve kendi penceresinde gösterir.
const { app, BrowserWindow, Menu, session } = require('electron');
const { spawn } = require('child_process');
const fs = require('fs');
const net = require('net');
const path = require('path');

const UYGULAMA = path.join(__dirname, '..', 'uygulama');
const PYTHON = process.env.SERVIS_PYTHON || path.join(UYGULAMA, '.venv',
  ...(process.platform === 'win32' ? ['Scripts', 'python.exe'] : ['bin', 'python']));

let pencere, sunucu, adres, basliyor = false;

const bosPort = () => new Promise((tamam, hata) => {
  const s = net.createServer().once('error', hata);
  s.listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => tamam(port)); });
});

function calistir(betik, ortam = {}) {
  const p = spawn(PYTHON, [betik], {
    cwd: UYGULAMA, windowsHide: true, env: { ...process.env, PYTHONUTF8: '1', ...ortam },
  });
  p.cikti = '';
  for (const akis of [p.stdout, p.stderr]) akis.on('data', (d) => { p.cikti = (p.cikti + d).slice(-4000); });
  p.bitti = new Promise((tamam) => {
    p.once('error', (e) => { p.cikti += e.message; tamam(-1); });
    p.once('exit', (kod) => tamam(kod));
  });
  return p;
}

async function sunucuyuBaslat() {
  if (!fs.existsSync(PYTHON)) {
    throw new Error('Python ortamı bulunamadı. uygulama/README.md içindeki kurulum adımlarını bir kez uygulayın.');
  }
  // Veritabanı yoksa kurar; varsa veriye dokunmaz, yalnızca eksik modülü ekler.
  const kurulum = calistir('kur.py');
  if (await kurulum.bitti !== 0) {
    console.error(kurulum.cikti);
    throw new Error("Veritabanı açılamadı. PostgreSQL'in çalıştığını ve şifresinin tanımlı olduğunu kontrol edin.");
  }
  const port = await bosPort();
  const p = sunucu = calistir('uygulama.py', { PORT: String(port) });
  let kapandi = false;
  p.bitti.then(() => {
    kapandi = true;
    if (sunucu === p && adres) { adres = null; hataGoster('Uygulama sunucusu beklenmedik şekilde kapandı.'); }
  });
  for (let i = 0; i < 100 && !kapandi; i++) {
    const yanit = await fetch(`http://127.0.0.1:${port}/giris`).catch(() => null);
    if (yanit?.ok) { adres = `http://127.0.0.1:${port}`; return; }
    await new Promise((r) => setTimeout(r, 150));
  }
  console.error(p.cikti);
  throw new Error('Uygulama sunucusu başlamadı. Ayrıntı için uygulamayı terminalden npm start ile açın.');
}

const sunucuyuDurdur = () => { const p = sunucu; sunucu = adres = null; p?.kill(); };

function hataGoster(metin) {
  if (pencere && !pencere.isDestroyed()) pencere.loadFile('durum.html', { query: { hata: metin } });
}

async function basla() {
  if (basliyor) return;
  basliyor = true;
  try {
    sunucuyuDurdur();
    await pencere.loadFile('durum.html');
    await sunucuyuBaslat();
    if (!pencere.isDestroyed()) await pencere.loadURL(adres);
  } catch (e) {
    hataGoster(e.message);
  } finally {
    basliyor = false;
  }
}

function pencereAc() {
  pencere = new BrowserWindow({
    width: 1280, height: 860, minWidth: 420, minHeight: 560, backgroundColor: '#f4f6fa',
    title: 'Teknik Servis', icon: path.join(__dirname, 'simge.ico'),
    // Oturum bellekte tutulur: uygulama kapanınca yeniden giriş gerekir.
    webPreferences: { partition: 'servis', contextIsolation: true, sandbox: true, nodeIntegration: false },
  });
  pencere.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  pencere.webContents.on('will-navigate', (olay, url) => {
    if (url.endsWith('/tekrar-dene')) { olay.preventDefault(); basla(); return; }
    if (!adres || new URL(url).origin !== adres) olay.preventDefault();
  });
  basla();
}

Menu.setApplicationMenu(Menu.buildFromTemplate([
  { label: 'Görünüm', submenu: [
    { label: 'Yenile', role: 'reload' },
    { label: 'Yakınlaştır', role: 'zoomIn', accelerator: 'CmdOrCtrl+=' }, { label: 'Uzaklaştır', role: 'zoomOut' },
    { label: 'Gerçek boyut', role: 'resetZoom' }, { type: 'separator' },
    { label: 'Tam ekran', role: 'togglefullscreen' }, { label: 'Çıkış', role: 'quit' }] },
  { label: 'Düzen', submenu: [
    { label: 'Geri al', role: 'undo' }, { label: 'Kes', role: 'cut' }, { label: 'Kopyala', role: 'copy' },
    { label: 'Yapıştır', role: 'paste' }, { label: 'Tümünü seç', role: 'selectAll' }] },
]));

if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.on('second-instance', () => { if (pencere) { if (pencere.isMinimized()) pencere.restore(); pencere.focus(); } });
  app.whenReady().then(() => {
    session.fromPartition('servis').setPermissionRequestHandler((_w, _izin, yanit) => yanit(false));
    pencereAc();
  });
  app.on('window-all-closed', () => app.quit());
  app.on('will-quit', sunucuyuDurdur);
}
