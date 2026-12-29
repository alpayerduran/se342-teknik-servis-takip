const hata = new URLSearchParams(location.search).get('hata');
if (hata) {
  document.getElementById('baslik').textContent = 'Uygulama açılamadı';
  document.getElementById('metin').textContent = hata;
  document.getElementById('tekrar').hidden = false;
}
