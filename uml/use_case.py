"""Use Case diyagramı — Teknik Servis ve Tamir Takip Sistemi.

UML 2.x gösterimi:
  - aktörler sistem sınırının dışında, kullanım senaryoları sınırın içinde,
  - aktör–senaryo ilişkisi (association): düz çizgi, ok ucu yok,
  - <<include>>: kesikli çizgi + açık ok ucu, temel senaryodan dahil edilen senaryoya,
  - <<extend>>: kesikli çizgi + açık ok ucu, genişleten senaryodan temel senaryoya (koşul köşeli parantezde).
Çizgilerin ilgisiz elipslerin üzerinden geçmediği, yerleşim denetleyicisiyle kontrol edilir.
Çalıştırma:  python use_case.py   ->  use_case.png, use_case.svg
"""
import math
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Ellipse, Rectangle, Circle

FONT = "Segoe UI"
INK = "#1F2937"
BLUE = "#1F3A5F"
FILL = "#EEF4FB"
UC_W, UC_H = 214, 76
W, H = 1490, 1310

# ---------------------------------------------------------------- yerleşim
L, C, R = 450, 760, 1090
UC = {
    "UC01": (530, 240, "UC-01", "Servis talebi aç"),
    "UC05": (500, 368, "UC-05", "Fiyat teklifine karar ver\n(kabul / ret)"),
    "UC08": (450, 494, "UC-08", "Durum geçmişini\ngörüntüle"),
    "UC02": (430, 608, "UC-02", "Talebi teknisyene ata"),
    "UC07": (530, 718, "UC-07", "Cihazı teslim et"),
    "UC12": (820, 300, "UC-12", "Cihazı kaydet"),
    "UC13": (520, 812, "UC-13", "Talebi yeniden ata"),
    "UC16": (420, 1160, "UC-16", "Ödemeyi kaydet"),
    "UC10": (480, 1040, "UC-10", "Karar bekleyen\nteklifleri listele"),
    "UC11": (760, 507, "UC-11", "Durum değişikliğini\nkaydet"),
    "UC03": (1090, 299, "UC-03", "Cihazı incele"),
    "UC04": (1090, 404, "UC-04", "Fiyat teklifi hazırla"),
    "UC14": (1060, 510, "UC-14", "Teklifi revize et"),
    "UC06": (1005, 638, "UC-06", "Onarımı tamamla"),
    "UC15": (1090, 161, "UC-15", "Bildirimleri görüntüle"),
    "UC09": (840, 1150, "UC-09", "Teknisyene atanmış\naçık talepleri listele"),
    "UC18": (785, 1025, "UC-18", "Gecikme uyarılarını\ngörüntüle"),
    "UC17": (1100, 1215, "UC-17", "Yönetici raporlarını\ngörüntüle"),
}
ACTORS = {  # ad: (x, y) — y gövde alt noktası; bağlantı noktası omuz hizası
    "Müşteri": (110, 194),
    "Servis Görevlisi": (110, 720),
    "Teknisyen": (1375, 438),
    "Servis Yöneticisi": (1375, 1215),
}
ASSOC = [
    ("Müşteri", "UC15"), ("Müşteri", "UC01"), ("Müşteri", "UC05"), ("Müşteri", "UC08"),
    ("Servis Görevlisi", "UC08"), ("Servis Görevlisi", "UC02"), ("Servis Görevlisi", "UC13"),
    ("Servis Görevlisi", "UC07"), ("Servis Görevlisi", "UC16"),
    ("Servis Görevlisi", "UC10"), ("Servis Görevlisi", "UC09"),
    ("Teknisyen", "UC15"), ("Teknisyen", "UC03"), ("Teknisyen", "UC04"), ("Teknisyen", "UC14"),
    ("Teknisyen", "UC06"), ("Teknisyen", "UC09"),
    ("Servis Görevlisi", "UC18"), ("Teknisyen", "UC18"),
    ("Servis Yöneticisi", "UC17"), ("Servis Yöneticisi", "UC18"),
]
INCLUDES = [  # (temel senaryo, etiket konumu 0..1 kaynak tarafından)
    ("UC01", 0.62), ("UC05", 0.5), ("UC02", 0.5), ("UC07", 0.62),
    ("UC03", 0.45), ("UC04", 0.5), ("UC06", 0.45),
]
EXTENDS = [  # (genişleten, temel, koşul)
    ("UC12", "UC01", "[cihaz sistemde kayıtlı değil]"),
]
BOX = (300, 62, 1225, 1295)


# ---------------------------------------------------------------- geometri
def on_ellipse(key, toward):
    x, y = UC[key][0], UC[key][1]
    dx, dy = toward[0] - x, toward[1] - y
    a, b = UC_W / 2, UC_H / 2
    t = 1.0 / math.sqrt((dx / a) ** 2 + (dy / b) ** 2)
    return x + dx * t, y + dy * t


def anchor(name):
    x, y = ACTORS[name]
    return (x + (30 if x < W / 2 else -30), y - 18)


def ell_value(key, p, pad=0.0):
    """<1 ise nokta (pad kadar büyütülmüş) elipsin içindedir."""
    x, y = UC[key][0], UC[key][1]
    a, b = UC_W / 2 + pad, UC_H / 2 + pad
    return ((p[0] - x) / a) ** 2 + ((p[1] - y) / b) ** 2


SEGMENTS = []   # (başlangıç, bitiş, bağlı elipsler, açıklama)
LABELS = []     # (x, y, genişlik, yükseklik)


def check_layout(pad=10):
    problems = []
    for s, e, ends, desc in SEGMENTS:
        for k in UC:
            if k in ends:
                continue
            for i in range(1, 200):
                t = i / 200
                p = (s[0] + (e[0] - s[0]) * t, s[1] + (e[1] - s[1]) * t)
                if ell_value(k, p, pad) < 1:
                    problems.append(f"{desc} -> {k} elipsine çok yakın/üstünden geçiyor")
                    break
        for lx, ly, lw, lh in LABELS:
            if desc.startswith("include") and abs(lx - (s[0] + e[0]) / 2) < 1 and False:
                continue
    for i, (lx, ly, lw, lh) in enumerate(LABELS):
        for k in UC:
            for cx in (lx - lw / 2, lx, lx + lw / 2):
                for cy in (ly - lh / 2, ly + lh / 2):
                    if ell_value(k, (cx, cy), 2) < 1:
                        problems.append(f"etiket #{i} {k} elipsine biniyor")
                        break
                else:
                    continue
                break
        for j, (mx, my, mw, mh) in enumerate(LABELS):
            if j > i and abs(lx - mx) < (lw + mw) / 2 and abs(ly - my) < (lh + mh) / 2:
                problems.append(f"etiket #{i} ile #{j} çakışıyor")
    return sorted(set(problems))


# ---------------------------------------------------------------- çizim
fig = plt.figure(figsize=(14.9, 13.1), dpi=200)
ax = fig.add_axes([0, 0, 1, 1])
ax.set_xlim(0, W)
ax.set_ylim(H, 0)
ax.axis("off")

ax.text(W / 2, 28, "Teknik Servis ve Tamir Takip Sistemi — Use Case Diyagramı",
        ha="center", va="center", fontsize=16, fontweight="bold", fontname=FONT, color=INK)
bx0, by0, bx1, by1 = BOX
ax.add_patch(Rectangle((bx0, by0), bx1 - bx0, by1 - by0, fill=False, lw=1.8, ec=BLUE))
ax.text((bx0 + bx1) / 2, by0 + 24, "Teknik Servis ve Tamir Takip Sistemi",
        ha="center", va="center", fontsize=12.5, fontweight="bold", fontname=FONT, color=BLUE)

for key, (x, y, code, name) in UC.items():
    ax.add_patch(Ellipse((x, y), UC_W, UC_H, fc=FILL, ec=BLUE, lw=1.4, zorder=3))
    two = "\n" in name
    ax.text(x, y - (19 if two else 11), code, ha="center", va="center",
            fontsize=10, fontweight="bold", fontname=FONT, color=BLUE, zorder=4)
    ax.text(x, y + (8 if two else 9), name, ha="center", va="center",
            fontsize=10.5, fontname=FONT, color=INK, zorder=4, linespacing=1.15)

for name, (x, y) in ACTORS.items():
    kw = dict(color=INK, lw=1.8, zorder=5, solid_capstyle="round")
    ax.add_patch(Circle((x, y - 48), 13, fill=False, ec=INK, lw=1.8, zorder=5))
    ax.plot([x, x], [y - 35, y + 8], **kw)
    ax.plot([x - 24, x + 24], [y - 20, y - 20], **kw)
    ax.plot([x, x - 20], [y + 8, y + 40], **kw)
    ax.plot([x, x + 20], [y + 8, y + 40], **kw)
    ax.text(x, y + 62, name, ha="center", va="center", fontsize=12,
            fontweight="bold", fontname=FONT, color=INK)

for actor_name, key in ASSOC:
    s = anchor(actor_name)
    e = on_ellipse(key, s)
    ax.plot([s[0], e[0]], [s[1], e[1]], color=INK, lw=1.3, zorder=2)
    SEGMENTS.append((s, e, {key}, f"ilişki {actor_name}–{key}"))

for src, lt in INCLUDES:
    s = on_ellipse(src, UC["UC11"][:2])
    e = on_ellipse("UC11", UC[src][:2])
    ax.plot([s[0], e[0]], [s[1], e[1]], ls=(0, (6, 4)), color=INK, lw=1.2, zorder=2)
    ang = math.atan2(e[1] - s[1], e[0] - s[0])
    for da in (+0.42, -0.42):   # açık ok ucu
        ax.plot([e[0], e[0] - 15 * math.cos(ang + da)], [e[1], e[1] - 15 * math.sin(ang + da)],
                color=INK, lw=1.3, zorder=2, solid_capstyle="round")
    mx, my = s[0] + (e[0] - s[0]) * lt, s[1] + (e[1] - s[1]) * lt
    ax.text(mx, my, "«include»", ha="center", va="center", fontsize=9, fontname=FONT,
            color=INK, zorder=4, bbox=dict(fc="white", ec="none", pad=0.8))
    SEGMENTS.append((s, e, {src, "UC11"}, f"include {src}"))
    LABELS.append((mx, my, 58, 16))

for src, dst, cond in EXTENDS:
    s = on_ellipse(src, UC[dst][:2])
    e = on_ellipse(dst, UC[src][:2])
    ax.plot([s[0], e[0]], [s[1], e[1]], ls=(0, (6, 4)), color=INK, lw=1.2, zorder=2)
    ang = math.atan2(e[1] - s[1], e[0] - s[0])
    for da in (+0.42, -0.42):
        ax.plot([e[0], e[0] - 15 * math.cos(ang + da)], [e[1], e[1] - 15 * math.sin(ang + da)],
                color=INK, lw=1.3, zorder=2, solid_capstyle="round")
    mx, my = (s[0] + e[0]) / 2, (s[1] + e[1]) / 2
    ax.text(mx, my - 9, "«extend»", ha="center", va="center", fontsize=9, fontname=FONT,
            color=INK, zorder=4, bbox=dict(fc="white", ec="none", pad=0.8))
    cx, cy = UC[src][0], UC[src][1] + UC_H / 2 + 14
    ax.text(cx, cy, cond, ha="center", va="center", fontsize=8.5, fontstyle="italic",
            fontname=FONT, color="#4B5563", zorder=4, bbox=dict(fc="white", ec="none", pad=0.6))
    SEGMENTS.append((s, e, {src, dst}, f"extend {src}"))
    LABELS.append((mx, my - 9, 58, 16))
    LABELS.append((cx, cy, 175, 15))

ax.text(bx1 - 12, by1 - 12,
        "UC-11: talep durumunu değiştiren her senaryoda zorunlu olarak çalışır (FR-07, BR-10).",
        ha="right", va="bottom", fontsize=9, fontstyle="italic", fontname=FONT, color="#4B5563")

problems = check_layout()
for p in problems:
    print("SORUN:", p)
fig.savefig("use_case.png", dpi=200, facecolor="white")
fig.savefig("use_case.svg", facecolor="white")
print("sorun sayısı:", len(problems))
sys.exit(1 if problems else 0)
