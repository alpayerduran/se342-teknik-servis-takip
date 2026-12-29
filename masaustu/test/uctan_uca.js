// Masaüstü uygulamasını gerçek Electron penceresinde baştan sona dener (TC-D01…TC-D06).
//   npm test
// Örnek kullanıcının veritabanına dokunmaz; ayrı bir veritabanı kurar ve sonunda siler.
const { spawn, spawnSync, execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const KOK = path.join(__dirname, '..');
const UYG = path.join(KOK, '..', 'uygulama');
const PY = path.join(UYG, '.venv', 'Scripts', 'python.exe');
const KANIT = path.join(UYG, 'kanit', '5_masaustu');
const DB = 'servis_takip_uygulama_test_masaustu';
const PORT = 9337;
const ortam = { ...process.env, SERVIS_UYGULAMA_DB: DB, PYTHONUTF8: '1' };
delete ortam.ELECTRON_RUN_AS_NODE;
const SIFRE = execFileSync(PY, ['-c', 'import ayar; print(ayar.DEMO_SIFRE)'], { cwd: UYG, env: ortam }).toString().trim();
const bekle = (ms) => new Promise((r) => setTimeout(r, ms));

let surec, ws, sayac = 0, profil;
const bekleyen = new Map();
const satirlar = [];
let kalan = 0;
const yaz = (s) => { satirlar.push(s); console.log(s); };
function dogrula(id, metin, kosul, ayrinti = '') {
  if (!kosul) kalan++;
  yaz(`${id}  ${kosul ? 'PASS' : 'FAIL'}  ${metin}${kosul ? '' : `  [${ayrinti}]`}`);
}

const komut = (method, params = {}) => new Promise((tamam, hata) => {
  const id = ++sayac;
  bekleyen.set(id, (m) => (m.error ? hata(new Error(m.error.message)) : tamam(m.result)));
  ws.send(JSON.stringify({ id, method, params }));
});
async function js(ifade) {
  const r = await komut('Runtime.evaluate', { expression: ifade, returnByValue: true, awaitPromise: true });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result.value;
}
async function kadar(ifade, sure = 20000) {
  for (const son = Date.now() + sure; Date.now() < son; await bekle(80)) {
    if (await js(ifade).catch(() => false)) return true;
  }
  throw new Error('Beklenen olmadı: ' + ifade);
}
async function ac(ek = {}) {
  surec = spawn(require('electron'), [KOK, `--remote-debugging-port=${PORT}`, `--user-data-dir=${profil}`], { env: { ...ortam, ...ek } });
  let hedef;
  for (let i = 0; i < 150 && !hedef; i++) {
    await bekle(100);
    hedef = await fetch(`http://127.0.0.1:${PORT}/json`).then((r) => r.json()).then((l) => l.find((x) => x.type === 'page')).catch(() => null);
  }
  ws = new WebSocket(hedef.webSocketDebuggerUrl);
  ws.onmessage = (e) => { const m = JSON.parse(e.data); bekleyen.get(m.id)?.(m); bekleyen.delete(m.id); };
  await new Promise((r) => { ws.onopen = r; });
}
async function kapat() {
  const bitti = new Promise((r) => surec.once('exit', r));
  js('window.close()').catch(() => {});
  await bitti;
}
// Yeni sayfa yüklenene kadar bekler: eski belgeye konan işaret kaybolmalı.
async function gecis(eylem) {
  await js('window.__eski = 1');
  await js(eylem);
  await kadar("!window.__eski && document.readyState === 'complete'");
}
const git = (yol) => gecis(`void (location.href = ${JSON.stringify(yol)})`);
const metin = () => js('document.body.innerText');
const ileti = () => js("document.querySelector('.ileti:not(.uyari)')?.innerText || ''");
const durum = () => js("document.querySelector('.durum').innerText");
const geciken = () => js("document.querySelector('a[href=\"/gecikmeler\"] .adet')?.firstChild.data | 0");
// Düğmeye basar; HTML doğrulaması kullanıcıdaki gibi çalışır.
const doldur = (form, alanlar, dugme = 'button') => gecis(`(() => {
  const f = document.querySelector(${JSON.stringify(form)}); const a = ${JSON.stringify(alanlar)};
  for (const k in a) { f.elements[k].value = a[k]; f.elements[k].dispatchEvent(new Event('change', { bubbles: true })); }
  f.querySelector(${JSON.stringify(dugme)}).click(); })()`);
const islem = (ad, alanlar = {}, dugme) => doldur(`form[action$="/${ad}"]`, alanlar, dugme);
async function giris(eposta, sifre = SIFRE) {
  if (await js("!!document.querySelector('form[action=\"/cikis\"]')")) await gecis("document.querySelector('form[action=\"/cikis\"] button').click()");
  await doldur('main form', { eposta, sifre });
}
const s = (ad) => `${ad}@servis.example`, m = (ad) => `${ad}@mail.example`;
async function resim(ad) {
  const { data } = await komut('Page.captureScreenshot', { format: 'jpeg', quality: 85 });
  fs.writeFileSync(path.join(KANIT, ad + '.jpg'), Buffer.from(data, 'base64'));
}
const sunucuPortu = () => js('location.port');
const kapali = (port) => fetch(`http://127.0.0.1:${port}/giris`).then(() => false, () => true);

async function yeniTalep(seri, ariza) {
  await git('/talepler');
  await gecis("[...document.querySelectorAll('a')].find(a => a.innerText === 'Yeni talep aç').click()");
  await doldur('main form', { cihaz: 'yeni', tur: 'Tablet', marka: 'Lenovo', model: 'Tab P12', seri, ariza });
  return js("location.pathname.split('/').pop()");
}

async function testler() {
  // ---- TC-D01
  await ac();
  await kadar("!!document.querySelector('[name=eposta]')");
  dogrula('TC-D01', 'Giriş ekranı kendi penceresinde açıldı', (await js('document.title')).startsWith('Giriş'));
  await resim('TC-D01_giris_ekrani');
  await giris(m('ayse.yilmaz'), 'yanlis-sifre');
  dogrula('TC-D01', 'Yanlış şifre reddedildi', (await ileti()) === 'E-posta veya şifre hatalı.', await ileti());
  await giris(m('ayse.yilmaz'));
  dogrula('TC-D01', 'Doğru şifreyle girildi', (await metin()).includes('Taleplerim'));

  // ---- TC-D02
  const no = await yeniTalep('MASAUSTU-1', 'Ekran titriyor.');
  const git1 = () => git('/talepler/' + no);
  dogrula('TC-D02', `FR-01 Müşteri talep ${no} açtı`, (await durum()) === 'Açıldı', await durum());
  const no2 = await yeniTalep('MASAUSTU-2', 'Şarj olmuyor.');
  await git('/talepler/4');
  dogrula('TC-D02', 'Yetki: müşteri başkasının talebini göremiyor', (await metin()).includes('Kayıt bulunamadı'));

  await giris(s('selin.aydin'));
  await git1(); await islem('ata', { teknisyen: '5' });
  dogrula('TC-D02', 'FR-02 Görevli Burak Şahin’e atadı', (await durum()) === 'Atandı');
  await islem('yeniden-ata', { teknisyen: '3', gerekce: 'Burak izinde' });
  dogrula('TC-D02', 'FR-09 Gerekçeyle Mert Kaya’ya devretti', (await metin()).includes('Burak Şahin → Mert Kaya'));
  await git('/talepler/' + no2); await islem('ata', { teknisyen: '3' });
  await git('/takip?teknisyen=3');
  dogrula('TC-D02', 'FR-08 İş takibi yeni işi teknisyene göre listeliyor', (await metin()).includes('Lenovo Tab P12'));

  await giris(s('mert.kaya'));
  await git1(); await islem('incele');
  dogrula('TC-D02', 'FR-03 Teknisyen incelemeyi başlattı', (await durum()) === 'İnceleniyor');
  await islem('teklif', { tutar: '0', gun: '3', aciklama: 'Ekran değişimi' });
  dogrula('TC-D02', 'FR-03 0 TL teklif reddedildi', (await ileti()).includes("0'dan büyük") && (await durum()) === 'İnceleniyor', await ileti());
  await resim('TC-D02_sifir_tutar_reddi');
  await islem('teklif', { tutar: '1250,50', gun: '3', aciklama: 'Ekran değişimi' });
  dogrula('TC-D02', 'FR-03 1.250,50 TL teklif verildi', (await durum()) === 'Teklif verildi' && (await metin()).includes('1.250,50 TL'));
  await islem('revize', { tutar: '1100', gun: '2', aciklama: 'Ekran değişimi, indirimli' });
  dogrula('TC-D02', 'FR-10 Teklif 1.100 TL olarak revize edildi', (await metin()).includes('1.100,00 TL') && (await metin()).includes('sürüm 2'));
  await git('/talepler/' + no2); await islem('incele'); await islem('teklif', { tutar: '900', gun: '1', aciklama: 'Soket değişimi' });

  await giris(m('ayse.yilmaz'));
  await git('/bildirimler');
  const once = await js("document.querySelectorAll('.bildirimler .yeni').length");
  await gecis("[...document.querySelectorAll('button')].find(b => b.innerText === 'Okundu').click()");
  const sonra = await js("document.querySelectorAll('.bildirimler .yeni').length");
  dogrula('TC-D02', 'FR-11 Bildirim okundu işaretlendi', once > 0 && sonra === once - 1, `${once} → ${sonra}`);
  await git1(); await islem('karar', {}, '[value=kabul]');
  dogrula('TC-D02', 'FR-04 Müşteri teklifi kabul etti, onarım başladı', (await durum()) === 'Onarımda');
  await git('/talepler/' + no2); await islem('karar', {}, '[value=ret]');
  dogrula('TC-D02', 'FR-05 İkinci teklif reddedildi, talep kapandı', (await metin()).includes('Teklif reddedildiği için talep kapandı'));

  await giris(s('mert.kaya')); await git1(); await islem('onarildi');
  dogrula('TC-D02', 'FR-06 Onarım tamamlandı', (await durum()) === 'Onarıldı');
  await giris(s('selin.aydin')); await git1();
  dogrula('TC-D02', 'FR-12 Ödeme alınmadan teslim düğmesi yok', !(await js("!!document.querySelector('form[action$=\"/teslim\"]')")));
  await islem('odeme', { yontem: 'CARD' });
  dogrula('TC-D02', 'FR-12 Kartla ödeme kaydedildi', (await metin()).includes('Ödendi'));
  await islem('teslim');
  dogrula('TC-D02', 'FR-06 Cihaz teslim edildi', (await durum()) === 'Teslim edildi', await ileti());
  dogrula('TC-D02', 'FR-07 Durum geçmişinde 7 kayıt var', (await js("document.querySelector('.gecmis').children.length")) === 7);
  await resim('TC-D02_teslim_edildi');

  // ---- TC-D03
  dogrula('TC-D03', 'Başlangıçta 3 gecikme', (await geciken()) === 3, String(await geciken()));
  await git('/gecikmeler'); await resim('TC-D03_uc_gecikme');
  await giris(s('elif.demir')); await git('/talepler/4');
  dogrula('TC-D03', 'FR-14 Talep 4’te uyarı görünüyor', (await metin()).includes('Onarım tahmini süreyi aştı'));
  await islem('onarildi');
  await giris(m('emre.koc')); await git('/gecikmeler');
  dogrula('TC-D03', 'BR-16 Müşteri gecikmeleri göremiyor', (await metin()).includes('Bu işlem için yetkiniz yok'));
  await giris(s('selin.aydin'));
  dogrula('TC-D03', 'FR-14 Onarım bitince sayaç 2', (await geciken()) === 2, String(await geciken()));
  await giris(m('emre.koc')); await git('/talepler/9'); await islem('karar', {}, '[value=kabul]');
  await giris(s('selin.aydin'));
  dogrula('TC-D03', 'FR-15 Teklif kabul edilince sayaç 1', (await geciken()) === 1, String(await geciken()));
  await giris(s('mert.kaya')); await git('/talepler/5'); await islem('revize', { tutar: '1650' });
  await giris(s('hakan.yildiz')); await git('/gecikmeler');
  dogrula('TC-D03', 'FR-15 Revizyondan sonra sayaç 0, “Geciken iş yok”', (await geciken()) === 0 && (await metin()).includes('Geciken iş yok.'));
  await resim('TC-D03_geciken_is_yok');
  await git('/raporlar');
  dogrula('TC-D02', 'FR-13 Yönetici raporları açıldı', (await js('document.title')).startsWith('Raporlar') && (await metin()).includes('Mert Kaya'));
  await resim('TC-D02_yonetici_raporlari');

  // ---- TC-D06
  const yer = await js('location.href');
  await js("void (location.href = 'https://example.com/')"); await bekle(700);
  dogrula('TC-D06', 'Dış siteye geçiş engellendi', (await js('location.href')) === yer, await js('location.href'));
  dogrula('TC-D06', 'Yeni pencere açma engellendi', (await js("window.open('https://example.com/') === null")) === true);
  dogrula('TC-D06', 'Sayfa Node.js’e erişemiyor', (await js('typeof require + typeof process')) === 'undefinedundefined');

  // ---- TC-D05
  const port = await sunucuPortu();
  await kapat(); await bekle(800);
  dogrula('TC-D05', 'Pencere kapanınca sunucu da kapandı', await kapali(port));
  await ac();
  await kadar("!!document.querySelector('[name=eposta]')");
  dogrula('TC-D05', 'Yeniden açılışta giriş isteniyor', true);
  await giris(s('selin.aydin')); await git1();
  dogrula('TC-D05', 'Teslim edilen talep kayıtlı duruyor', (await durum()) === 'Teslim edildi');
  await kapat();

  // ---- TC-D04
  await ac({ PGPORT: '1' });
  await kadar("document.getElementById('baslik')?.innerText === 'Uygulama açılamadı'", 40000);
  dogrula('TC-D04', 'Veritabanı yokken anlaşılır hata iletisi', (await metin()).includes('Veritabanı açılamadı'));
  await resim('TC-D04_veritabani_yok');
  await gecis("document.getElementById('tekrar').click()");
  await kadar("document.getElementById('baslik')?.innerText === 'Uygulama açılamadı'", 40000);
  dogrula('TC-D04', '“Yeniden dene” çalıştı, pencere çökmedi', surec.exitCode === null);
  await kapat();
}

(async () => {
  fs.mkdirSync(KANIT, { recursive: true });
  profil = fs.mkdtempSync(path.join(os.tmpdir(), 'servis-masaustu-'));
  yaz(`Masaüstü uçtan uca test – ${new Date().toLocaleString('tr-TR')}`);
  yaz(`Electron ${require('electron/package.json').version}, veritabanı ${DB} (schema.sql + seed.sql ile sıfırdan)`);
  execFileSync(PY, ['kur.py', '--sifirla'], { cwd: UYG, env: ortam });
  try { await testler(); } catch (e) { kalan++; yaz('DURDU  ' + e.message); await resim('durdugu_an').catch(() => {}); surec?.kill(); }
  spawnSync(PY, ['-c', `import ayar, psycopg; psycopg.connect(**ayar.baglanti_bilgisi("postgres"), autocommit=True).execute('DROP DATABASE IF EXISTS "${DB}" WITH (FORCE)')`], { cwd: UYG, env: ortam });
  const p = satirlar.filter((x) => /  PASS  /.test(x)).length;
  yaz(`Sonuç: ${p} kontrol geçti, ${kalan} kaldı`);
  fs.writeFileSync(path.join(KANIT, 'uctan_uca.txt'), satirlar.join('\n') + '\n');
  await bekle(500);
  try { fs.rmSync(profil, { recursive: true, force: true }); } catch { /* geçici klasör */ }
  process.exit(kalan ? 1 : 0);
})();
