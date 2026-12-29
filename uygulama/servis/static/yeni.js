// "Yeni cihaz ekle" seçilince cihaz alanlarını gösterir ve zorunlu yapar.
const secim = document.getElementById("cihaz");
const alan = document.getElementById("yeni-cihaz");
function guncelle() {
  const yeni = secim.value === "yeni";
  alan.hidden = !yeni;
  alan.querySelectorAll("input").forEach((i) => { i.required = yeni; });
}
secim.addEventListener("change", guncelle);
guncelle();
