"""Buat ikon aplikasi Android dari kepala maskot Crimmy (assets/crimmy-kepala.png, dibuat
tools/merek/buat_ikon.py).

Dipanggil build-android.ps1 tiap build, supaya ikon bawaan Tauri tidak pernah terbawa lagi. Butuh Pillow.

- Ikon lama (Android < 8 dan beberapa peluncur): mipmap-*/ic_launcher.png dan ic_launcher_round.png = kepala Crimmy di
  atas lingkaran berwarna latar.
- Ikon adaptif (Android 8+): latar polos BACKGROUND + mipmap-*/ic_launcher_foreground.png. Kepala menempati 56% kanvas
  108 dp, jadi seluruhnya di dalam zona aman 66 dp dan peluncur bebas memotong bentuknya (bulat, squircle).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
RES = ROOT / "client-rs" / "gen" / "android" / "app" / "src" / "main" / "res"
BACKGROUND = "#FFF1E0"  # krem: garis tepi dan topi gelap Crimmy tenggelam di latar gelap
# kerapatan -> (ikon lama px, latar depan adaptif px)
SIZES = {"mdpi": (48, 108), "hdpi": (72, 162), "xhdpi": (96, 216), "xxhdpi": (144, 324), "xxxhdpi": (192, 432)}

ADAPTIVE = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""
COLOR = f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{BACKGROUND}</color>
</resources>
"""


def main() -> int:
    if not RES.is_dir():
        print(f"folder res Android tidak ada: {RES}", file=sys.stderr)
        return 1
    head = Image.open(ASSETS / "crimmy-kepala.png").convert("RGBA")

    def placed(canvas: Image.Image, fill: float) -> Image.Image:
        k = canvas.width * fill / max(head.size)
        art = head.resize((round(head.width * k), round(head.height * k)), Image.LANCZOS)
        canvas.alpha_composite(art, ((canvas.width - art.width) // 2, (canvas.height - art.height) // 2))
        return canvas

    for density, (legacy, adaptive) in SIZES.items():
        folder = RES / f"mipmap-{density}"
        folder.mkdir(parents=True, exist_ok=True)
        # Lingkaran digambar 4x lalu diperkecil supaya tepinya halus.
        disc = Image.new("RGBA", (legacy * 4, legacy * 4), (0, 0, 0, 0))
        ImageDraw.Draw(disc).ellipse((0, 0, legacy * 4 - 1, legacy * 4 - 1), fill=BACKGROUND)
        icon = placed(disc.resize((legacy, legacy), Image.LANCZOS), 0.72)
        icon.save(folder / "ic_launcher.png")
        icon.save(folder / "ic_launcher_round.png")
        placed(Image.new("RGBA", (adaptive, adaptive), (0, 0, 0, 0)), 0.56).save(folder / "ic_launcher_foreground.png")
    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(ADAPTIVE, encoding="utf-8")
    (anydpi / "ic_launcher_round.xml").write_text(ADAPTIVE, encoding="utf-8")
    (RES / "values" / "ic_launcher_background.xml").write_text(COLOR, encoding="utf-8")
    print("ikon Android dibuat dari crimmy-kepala.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
