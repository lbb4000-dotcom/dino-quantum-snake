"""Convert the owner-supplied illustrations, ten 1280x720 scenes, launcher icons and the site emblem. No network."""
import argparse
from pathlib import Path
from io import BytesIO
from PIL import Image, ImageOps, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
PORTRAITS = "artem_hero tema_shield tihomir yana doctor_ekaterina professor_irina villain_leonid".split()
SCENES = ["scene_01_base_hub","scene_02_prologue_morning","scene_03_prologue_invasion","scene_04_prologue_launch",
          "scene_05_season2_lava","scene_06_season3_ice","scene_07_season45_storm_citadel","scene_08_finale_tea",
          "scene_09_prologue_irina","scene_10_prologue_alarm"]
BG = "#050816"
ICON_SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")
ICON_CANVAS = 432            # Android adaptive layers: 108 dp at 4 px/dp.
ICON_SAFE = 312              # 72.2% of the canvas: the whole supplied square sits in the central safe zone.
ICON_PAD = (ICON_CANVAS - ICON_SAFE) // 2

def border_mean(img):
    """Average colour of the outermost pixel ring (corner pixels counted once)."""
    px = img.load()
    w, h = img.size
    total = [0, 0, 0]
    count = 0
    for x in range(w):
        for y in (0, h - 1):
            c = px[x, y]
            for k in range(3):
                total[k] += c[k]
            count += 1
    for y in range(1, h - 1):
        for x in (0, w - 1):
            c = px[x, y]
            for k in range(3):
                total[k] += c[k]
            count += 1
    return tuple((total[k] + count // 2) // count for k in range(3))

def adaptive_foreground(art, mean_rgb):
    """Keep the whole illustration inside the central ~72% safe zone and grow the outer ring
    radially from the illustration's boundary pixels. Rays continue outward instead of ending
    in a hard square; the bottom armour flows into its natural colour. A gentle blur fades in
    toward the outer edge. The centre is the clean LANCZOS resample of the supplied source."""
    size = ICON_SAFE
    inset = art.resize((size, size), Image.Resampling.LANCZOS)
    data = inset.load()
    canvas = Image.new("RGB", (ICON_CANVAS, ICON_CANVAS), mean_rgb)
    canvas.paste(inset, (ICON_PAD, ICON_PAD))
    out = canvas.load()
    center = (ICON_CANVAS - 1) / 2.0
    half = (size - 1) / 2.0
    last = size - 1
    for y in range(ICON_CANVAS):
        dy = y - center
        for x in range(ICON_CANVAS):
            dx = x - center
            reach = max(abs(dx), abs(dy))
            if reach <= half:
                continue
            # Project the pixel onto the inset boundary along the ray from the centre.
            fx = min(max(dx * half / reach + half, 0.0), float(last))
            fy = min(max(dy * half / reach + half, 0.0), float(last))
            x0 = int(fx)
            y0 = int(fy)
            x1 = min(x0 + 1, last)
            y1 = min(y0 + 1, last)
            tx = fx - x0
            ty = fy - y0
            a = data[x0, y0]
            b = data[x1, y0]
            c = data[x0, y1]
            d = data[x1, y1]
            r = (a[0] * (1 - tx) + b[0] * tx) * (1 - ty) + (c[0] * (1 - tx) + d[0] * tx) * ty
            g = (a[1] * (1 - tx) + b[1] * tx) * (1 - ty) + (c[1] * (1 - tx) + d[1] * tx) * ty
            bl = (a[2] * (1 - tx) + b[2] * tx) * (1 - ty) + (c[2] * (1 - tx) + d[2] * tx) * ty
            out[x, y] = (int(r + 0.5), int(g + 0.5), int(bl + 0.5))
    # Feather the stretched ring into a softly blurred copy; the inset itself stays untouched.
    soft = canvas.filter(ImageFilter.GaussianBlur(1.2))
    src = canvas.load()
    dst = soft.load()
    outer = ICON_CANVAS - 1 - ICON_PAD
    for y in range(ICON_CANVAS):
        dy = y - center
        for x in range(ICON_CANVAS):
            dx = x - center
            reach = max(abs(dx), abs(dy))
            if reach <= half:
                continue
            t = min((reach - half) / (outer - half), 1.0)
            a = src[x, y]
            b = dst[x, y]
            out[x, y] = (int(a[0] * (1 - t) + b[0] * t + 0.5), int(a[1] * (1 - t) + b[1] * t + 0.5), int(a[2] * (1 - t) + b[2] * t + 0.5))
    canvas.paste(inset, (ICON_PAD, ICON_PAD))
    return canvas.convert("RGBA")

def launcher_icons(root, out, testing):
    """Build the launcher/RuStore icons from app_icon.* only; the in-game emblem is separate."""
    src = root / "assets_raw" / "emblem"
    files = [f for f in src.glob("*") if f.stem.lower() == "app_icon" and f.suffix.lower() in ICON_SUFFIXES]
    if len(files) > 1:
        raise ValueError("Duplicate app_icon")
    if files:
        with Image.open(files[0]) as im:
            art = ImageOps.exif_transpose(im).convert("RGB")
        if art.width != art.height:
            side = min(art.size)
            left = (art.width - side) // 2
            top = (art.height - side) // 2
            art = art.crop((left, top, left + side, top + side))
    elif testing:
        art = Image.new("RGB", (512, 512), (40, 182, 164))
        draw = ImageDraw.Draw(art)
        draw.ellipse((84, 84, 428, 428), fill=(240, 160, 64))
        draw.ellipse((150, 150, 362, 362), fill=(214, 74, 72))
        draw.rectangle((212, 72, 300, 210), fill=(114, 208, 250))
        draw.text((168, 244), "TEST app_icon", fill=(7, 18, 41), font_size=30)
    else:
        raise FileNotFoundError(src / "app_icon")
    mean = border_mean(art)
    out.joinpath("icons").mkdir(parents=True, exist_ok=True)
    out.parent.joinpath("build").mkdir(exist_ok=True)
    art.resize((192, 192), Image.Resampling.LANCZOS).save(out / "icons/main.png", optimize=True)
    Image.new("RGB", (ICON_CANVAS, ICON_CANVAS), mean).save(out / "icons/background.png", optimize=True)
    adaptive_foreground(art, mean).save(out / "icons/foreground.png", optimize=True)
    art.resize((512, 512), Image.Resampling.LANCZOS).save(root / "build/rustore-icon-512.png", optimize=True)
    print("app_icon mean edge RGB", mean, "safe zone %.1f%%" % (100.0 * ICON_SAFE / ICON_CANVAS))

def convert(root, testing=False):
    if (root / "assets_raw").is_dir():
        (root / "assets_raw/.gdignore").touch(exist_ok=True)
    out = root / "assets"
    for folder in ("portraits", "ui", "icons", "scenes", "brand"):
        (out / folder).mkdir(parents=True, exist_ok=True)
    for name in SCENES:
        src = root / "assets_raw" / "scenes"
        files = [f for f in src.glob("*") if f.stem.lower() == name
                 and f.suffix.lower() in (".png", ".jpg", ".jpeg")]
        if len(files) > 1:
            raise ValueError(f"Duplicate {name}")
        if files:
            with Image.open(files[0]) as im:
                img = ImageOps.fit(ImageOps.exif_transpose(im).convert("RGB"), (1280, 720), Image.Resampling.LANCZOS)
        elif testing:
            img = Image.new("RGB", (1280, 720), BG)
            ImageDraw.Draw(img).text((40, 340), "TEST " + name, fill="white", font_size=40)
        else:
            raise FileNotFoundError(src / name)
        data = BytesIO()
        img.save(data, "WEBP", quality=86, method=6)
        if data.tell() > 280000:
            # Sub-pixel denoise only for dense art; keeps 1280x720 and quality=86.
            from PIL import ImageFilter
            data = BytesIO()
            img.filter(ImageFilter.GaussianBlur(0.3)).save(data, "WEBP", quality=86, method=6)
        if data.tell() > 280000:
            raise ValueError(f"{name} exceeds 280 KB: {data.tell()}")
        (out / "scenes" / (name + ".webp")).write_bytes(data.getvalue())
    for name in PORTRAITS + ["app_emblem", "credits_duo"]:
        logo = name == "app_emblem"
        wide = name == "credits_duo"
        size = (1024, 576) if wide else (512, 512)
        src = root / "assets_raw" / ("emblem" if logo else "portraits")
        files = [f for f in src.glob("*") if f.stem.lower() == name
                 and f.suffix.lower() in (".png", ".jpg", ".jpeg")]
        if len(files) > 1:
            raise ValueError(f"Duplicate {name}")
        if files:
            with Image.open(files[0]) as im:
                rgba = ImageOps.exif_transpose(im).convert("RGBA")
                base = Image.new("RGB", rgba.size, BG)
                base.paste(rgba, mask=rgba.getchannel("A"))
                img = ImageOps.fit(base, size, Image.Resampling.LANCZOS)
        elif testing:
            img = Image.new("RGB", size, BG)
            ImageDraw.Draw(img).text((40,240), "TEST " + name, fill="white", font_size=26)
        else:
            raise FileNotFoundError(src / name)
        limit = 180000 if wide else 110000 if logo else 90000
        path = out / ("ui" if logo or wide else "portraits") / (name + ".webp")
        if logo:
            # Outer metal rim starts 26 pixels from each side. Two-pixel alpha ramp.
            from math import hypot
            mask = Image.new("L", size)
            mask.putdata([round(255 * min(1, max(0, (231-hypot(x-255.5,y-255.5))/2)))
                          for y in range(512) for x in range(512)])
            img.putalpha(mask)
        for q in range(94, 19, -2):
            data = BytesIO()
            img.save(data, "WEBP", quality=q, method=6)
            if data.tell() < limit:
                path.write_bytes(data.getvalue())
                break
        else:
            raise ValueError(name)
        if logo:
            # The inner emblem stays the splash/profile artwork. Launcher icons are built separately from app_icon.
            badge = img
            boot = Image.new("RGB", size, BG)
            boot.paste(badge, mask=mask)
            boot.resize((384,384), Image.Resampling.LANCZOS).save(out / "ui/boot.png", optimize=True)
    launcher_icons(root, out, testing)
    # Site emblem: the original SVG is rendered by Godot into a transparent PNG
    # in assets_raw/brand/mamazanuda_logo.png. Keep its aspect ratio, no crop.
    brand_src = root / "assets_raw" / "brand"
    brand_files = [f for f in brand_src.glob("*") if f.stem.lower() == "mamazanuda_logo"
                   and f.suffix.lower() in (".png", ".webp")]
    if len(brand_files) > 1:
        raise ValueError("Duplicate mamazanuda_logo")
    if brand_files:
        with Image.open(brand_files[0]) as im:
            rgba = ImageOps.exif_transpose(im).convert("RGBA")
            height = 180
            width = max(1, round(rgba.width * height / rgba.height))
            brand = rgba.resize((width, height), Image.Resampling.LANCZOS)
    elif testing:
        brand = Image.new("RGBA", (422, 180), (0, 0, 0, 0))
        ImageDraw.Draw(brand).text((20, 70), "TEST mamazanuda", fill=(43, 77, 102, 255), font_size=28)
    else:
        raise FileNotFoundError(brand_src / "mamazanuda_logo.png")
    brand_data = BytesIO()
    brand.save(brand_data, "WEBP", quality=90, method=6)
    if brand_data.tell() > 120000:
        raise ValueError("mamazanuda_logo exceeds 120 KB")
    (out / "brand" / "mamazanuda_logo.webp").write_bytes(brand_data.getvalue())
    for path in sorted(out.glob("*/*")):
        if path.suffix not in (".webp", ".png"):
            continue
        with Image.open(path) as check:
            print(path.relative_to(root).as_posix(), *check.size, path.stat().st_size)
            check.verify()

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--test-root", type=Path, help="Isolated fixture directory, allow placeholders")
    args = parser.parse_args()
    if args.test_root and args.test_root.resolve() == ROOT:
        parser.error("Use an isolated fixture directory")
    convert(args.test_root or ROOT, args.test_root is not None)
