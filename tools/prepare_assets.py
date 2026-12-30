"""Convert the owner-supplied illustrations, eleven 1280x720 scenes, launcher icons, the site emblem and the Hangar Dino-Snake. No network."""
import argparse
import hashlib
import json
from collections import deque
from datetime import datetime
from pathlib import Path
from io import BytesIO
from PIL import Image, ImageOps, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
PORTRAITS = "artem_hero tema_shield tihomir yana doctor_ekaterina professor_irina villain_leonid".split()
SCENES = ["scene_01_base_hub","scene_02_prologue_morning","scene_03_prologue_invasion","scene_04_prologue_launch",
          "scene_05_season2_lava","scene_06_season3_ice","scene_07_season45_storm_citadel","scene_08_finale_tea",
          "scene_09_prologue_irina","scene_10_prologue_alarm","scene_11_dino_park"]
BG = "#050816"
ICON_SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")
ICON_CANVAS = 432            # Android adaptive layers: 108 dp at 4 px/dp.
ICON_SAFE = 312              # 72.2% of the canvas: the whole supplied square sits in the central safe zone.
ICON_PAD = (ICON_CANVAS - ICON_SAFE) // 2
HANGAR_WIDTH = 640
HANGAR_PAD = 12
HANGAR_MAX_BYTES = 80000
HANGAR_EDGE_TOLERANCE = 12
# Variant A interface illustrations, Batch 4 dinosaur portraits and Batch 5 bosses/crown. Every
# icon is a 256x256 RGBA WebP kept inside a strict budget by lowering only the lossy RGB quality;
# alpha stays at quality 100. The original twenty keep their accepted 20-30 KiB budget; the ten
# detailed full-colour dinosaurs and the five boss/finale illustrations have a 20-35 KiB budget.
UI_ART_EDGE = 256
UI_ART_MIN_BYTES = 20 * 1024
UI_ART_MAX_BYTES = 30 * 1024
DINO_ART_MIN_BYTES = 20 * 1024
DINO_ART_MAX_BYTES = 35 * 1024
UI_TALENT_NAMES = ["talent_0_length","talent_1_dash","talent_2_magnet","talent_3_charge","talent_4_guard","talent_5_coins"]
UI_GEAR_NAMES = ["gear_00_fangs","gear_01_cryo","gear_02_blade","gear_03_carbon","gear_04_ankylo","gear_05_aegis",
                 "gear_06_raptor","gear_07_turbine","gear_08_supernova","gear_09_greed","gear_10_magnet","gear_11_metatron"]
DINO_ART_NAMES = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex",
                  "dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
# v2.9.3 DEF-18c: ten owner-painted action poses, one per rescued species (all face right).
DINO_ACTION_ART_NAMES = [name + "_action" for name in DINO_ART_NAMES]
# v2.9.7 DEF-18g Step A2: thirty owner-delivered Variant-2 animation frames (1024x1024 RGBA PNG).
# Eight land species get walk1/walk2/trans; Mosa gets swim/peak/splash_dive; Ptera gets
# takeoff/flight_up/flight_down. Canvas names match the engine's EXT_FRAME_SLUGS exactly
# (the transition frame is `*_trans`, both for TRANS_IN and TRANS_OUT).
DINO_ANIM_ART_NAMES = [
    name + "_" + suffix
    for name in (DINO_ART_NAMES[i] for i in (0, 1, 4, 5, 6, 7, 8, 9))
    for suffix in ("walk1", "walk2", "trans")
] + [
    "dino_02_mosa_swim", "dino_02_mosa_peak", "dino_02_mosa_splash_dive",
    "dino_03_ptera_takeoff", "dino_03_ptera_flight_up", "dino_03_ptera_flight_down",
]
DINO_ANIM_MIN_BYTES = 20 * 1024
DINO_ANIM_MAX_BYTES = 30 * 1024
BOSS_ART_NAMES = ["boss_0_raptor","boss_1_spino","boss_2_mosa","boss_3_ptera","boss_4_rex"]
CROWN_ART_NAMES = ["arena_crown"]
UI_ART_NAMES = ["chest_common","chest_gold"] + UI_TALENT_NAMES + UI_GEAR_NAMES
DETAILED_ART_NAMES = DINO_ART_NAMES + BOSS_ART_NAMES + CROWN_ART_NAMES
DETAILED_UI_ART_NAMES = DETAILED_ART_NAMES + DINO_ACTION_ART_NAMES
# Append the ten new action poses after the accepted thirty-six, keeping their provenance
# indices byte-for-byte compatible with earlier releases: 20 icons + 10 idle + 5 bosses/crown
# + 10 action poses = 46 owner UI illustrations.
# Step A2 appends the thirty delivered Variant-2 animation frames after those 46:
# 46 + 30 = 76 owner illustrations, zero fallbacks. Existing entries keep their order.
ALL_UI_ART_NAMES = UI_ART_NAMES + DETAILED_ART_NAMES + DINO_ACTION_ART_NAMES + DINO_ANIM_ART_NAMES

def prepare_ui_art(root, testing=False, allow_missing=False):
    """Resample the owner's transparent comic-techno icons and dinosaurs; never synthesize production artwork."""
    raw = root / "assets_raw/ui"
    out = root / "assets/ui"
    out.mkdir(parents=True, exist_ok=True)
    missing = []
    provenance = []
    for name in ALL_UI_ART_NAMES:
        is_dino = name in DINO_ART_NAMES or name in DINO_ACTION_ART_NAMES or name in DINO_ANIM_ART_NAMES
        is_anim = name in DINO_ANIM_ART_NAMES
        if is_anim:
            # New animation frames use the strict 20-30 KiB RGBA budget requested for Step A2.
            folders = (raw / "dino",)
            destination, low_bytes, high_bytes = out / "dino", DINO_ANIM_MIN_BYTES, DINO_ANIM_MAX_BYTES
        elif is_dino:
            folders = (raw / "dino",)
            destination, low_bytes, high_bytes = out / "dino", DINO_ART_MIN_BYTES, DINO_ART_MAX_BYTES
        elif name in BOSS_ART_NAMES:
            folders = (raw / "bosses",)
            destination, low_bytes, high_bytes = out / "bosses", DINO_ART_MIN_BYTES, DINO_ART_MAX_BYTES
        elif name in CROWN_ART_NAMES:
            folders = (raw,)
            destination, low_bytes, high_bytes = out, DINO_ART_MIN_BYTES, DINO_ART_MAX_BYTES
        else:
            # Earlier batches are flat or live in gear/ and talents/. Detailed art is routed above.
            folders = (raw, raw / ("gear" if name.startswith("gear_") else "talents"))
            destination, low_bytes, high_bytes = out, UI_ART_MIN_BYTES, UI_ART_MAX_BYTES
        candidates = []
        for folder in folders:
            candidates += [f for f in folder.glob("*") if f.stem.lower() == name and f.suffix.lower() in (".png", ".webp")]
        if len(candidates) > 1:
            raise ValueError(f"Duplicate UI artwork {name}: {candidates}")
        if candidates:
            with Image.open(candidates[0]) as im:
                rgba = ImageOps.exif_transpose(im).convert("RGBA")
            # Batch 5 owner PNGs were inspected individually: every one is RGBA 1024x1024
            # with real transparency (min alpha 0, transparent corners, thousands of partial
            # edge pixels), so no solid-background cutout is applied. The ten v2.9.3 action
            # PNGs are checked here as well: real RGBA stays untouched, an opaque delivery is
            # knocked out only through the outer-frame flood fill, and an empty alpha fails.
            # Premultiplied RGBa resampling avoids dark/white halos around transparent silhouettes.
            if name in DINO_ACTION_ART_NAMES or is_anim:
                alpha = rgba.getchannel("A")
                alpha_min, alpha_max = alpha.getextrema()
                if alpha_min == 255:
                    rgba = cutout_solid_background(rgba)
                    alpha = rgba.getchannel("A")
                    alpha_min, alpha_max = alpha.getextrema()
                corners = [rgba.getpixel((0,0))[3],rgba.getpixel((rgba.width-1,0))[3],
                           rgba.getpixel((0,rgba.height-1))[3],rgba.getpixel((rgba.width-1,rgba.height-1))[3]]
                partial = sum(1 for value in alpha.get_flattened_data() if 0 < value < 255)
                label = "animation frame" if is_anim else "action"
                if alpha_min != 0 or alpha_max != 255 or max(corners) != 0 or not partial:
                    raise ValueError(f"{name}: {label} source must be a real antialiased transparent RGBA cutout (alpha {alpha_min}..{alpha_max}, corners {corners}, partial {partial})")
            icon = rgba.convert("RGBa").resize((UI_ART_EDGE, UI_ART_EDGE), Image.Resampling.LANCZOS).convert("RGBA")
            if (name in DINO_ACTION_ART_NAMES or is_anim) and icon.getchannel("A").getextrema() != (0, 255):
                raise ValueError(f"{name}: {'animation frame' if is_anim else 'action'} artwork lost real transparency during RGBA resampling")
        elif testing:
            icon = Image.new("RGBA", (UI_ART_EDGE, UI_ART_EDGE), (0, 0, 0, 0))
            draw = ImageDraw.Draw(icon)
            shade = (70 + 7 * len(name)) % 160 + 70
            draw.ellipse((28, 28, 228, 228), fill=(shade, 170, 220, 255), outline=(255, 203, 88, 255), width=10)
            draw.ellipse((82, 82, 174, 174), fill=(28, 104, 142, 255))
            draw.line((58, 192, 190, 58), fill=(79, 255, 225, 255), width=8)
        else:
            missing.append(name)
            continue
        # Encoder size is monotone in RGB quality: binary-search the richest version that fits.
        low, high = 30, 100
        encoded = None
        used_quality = 0
        lossless = False
        while low <= high:
            quality = (low + high) // 2
            data = BytesIO()
            icon.save(data, "WEBP", quality=quality, method=6, alpha_quality=100)
            if data.tell() <= high_bytes:
                encoded = data.getvalue()
                used_quality = quality
                low = quality + 1
            else:
                high = quality - 1
        # Step A2 animation frames: every delivered RGBA WebP must land inside the strict
        # 20-30 KiB target. Method-6 quality search gives the richest lossy version under the cap.
        # Very simple silhouettes compress below 20 KiB even at quality 100: keep them lossless
        # when that fits. The two Brachiosaurus walk frames are still slightly over the cap when
        # lossless, so use the richest method-0 quality whose output lands inside 20-30 KiB.
        if is_anim and not testing:
            if not (encoded is not None and low_bytes <= len(encoded) <= high_bytes):
                lossless_data = BytesIO()
                icon.save(lossless_data, "WEBP", lossless=True, quality=100, method=6)
                if low_bytes <= lossless_data.tell() <= high_bytes:
                    encoded = lossless_data.getvalue()
                    used_quality = 100
                    lossless = True
            if not (encoded is not None and low_bytes <= len(encoded) <= high_bytes):
                encoded = None
                for alt_quality in range(100, 29, -1):
                    alt_data = BytesIO()
                    icon.save(alt_data, "WEBP", quality=alt_quality, method=0, alpha_quality=100)
                    if low_bytes <= alt_data.tell() <= high_bytes:
                        encoded = alt_data.getvalue()
                        used_quality = alt_quality
                        lossless = False
                        break
        # The two slender long-tailed portraits compress below 20 KiB even at the richest lossy
        # setting. Lossless RGBA WebP keeps their fine lines and lands inside the same 20-35 KiB
        # window without padding or artificial bytes. Other illustrations keep their lossy output.
        if name in DETAILED_UI_ART_NAMES and encoded is not None and len(encoded) < low_bytes and not testing:
            lossless_data = BytesIO()
            icon.save(lossless_data, "WEBP", lossless=True, quality=100, method=6)
            if low_bytes <= lossless_data.tell() <= high_bytes:
                encoded = lossless_data.getvalue()
                used_quality = 100
                lossless = True
        if encoded is None or (len(encoded) < low_bytes and not testing):
            raise ValueError(f"{name}: no RGBA WebP inside the {low_bytes//1024}-{high_bytes//1024} KiB budget (last {0 if encoded is None else len(encoded)} bytes)")
        destination.mkdir(parents=True, exist_ok=True)
        (destination / (name + ".webp")).write_bytes(encoded)
        if candidates:
            # Production manifests name the exact owner file and its digest. QA placeholders are
            # never produced here, so the manifest cannot accidentally label a fallback as owner.
            source = candidates[0]
            provenance.append({
                "name": name + ".webp",
                "sha256": hashlib.sha256(encoded).hexdigest(),
                "bytes": len(encoded),
                "size": [UI_ART_EDGE, UI_ART_EDGE],
                "mode": "RGBA",
                "quality": used_quality,
                "encoding": "lossless" if lossless else "lossy-rgba",
                "provenance": "owner",
                "source": source.relative_to(root).as_posix(),
                "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
            })
        print(name + ".webp", f"{UI_ART_EDGE}x{UI_ART_EDGE}", len(encoded), "bytes", "quality", used_quality, "lossless" if lossless else "lossy", flush=True)
    if missing and not testing:
        if allow_missing:
            print("WARNING: owner artwork not delivered: " + ", ".join(missing))
        else:
            raise FileNotFoundError("Missing owner UI artwork: " + ", ".join(missing))
    if not testing and not missing and len(provenance) == len(ALL_UI_ART_NAMES):
        manifest = root / "build/v2.6.0-ui-art-provenance.json"
        manifest.parent.mkdir(parents=True, exist_ok=True)
        manifest.write_text(json.dumps({
            "version": "2.6.0",
            "version_code": 21,
            "recorded": datetime.now().astimezone().isoformat(timespec="seconds"),
            "owner_count": len(provenance),
            "fallback_count": 0,
            "entries": provenance,
        }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
        print("provenance", manifest.relative_to(root).as_posix(), len(provenance), "owner, 0 fallback", flush=True)
    return missing

def cutout_solid_background(image):
    """Knock out only the flat backdrop connected to the outer frame.

    Flooding stops at the first outline pixel, so pale teeth and highlights enclosed by the
    artwork stay opaque. Pixels on the outer contour receive a fractional alpha from their
    colour distance to the sampled backdrop; their RGB is un-mixed from that backdrop to
    avoid a white fringe on dark panels. This path is used only when no alpha is present.
    """
    rgba = image.convert("RGBA")
    w, h = rgba.size
    rgb = rgba.convert("RGB")
    pix = rgb.load()
    border = [pix[x, y] for x in range(w) for y in (0, h - 1)]
    border += [pix[x, y] for y in range(1, h - 1) for x in (0, w - 1)]
    border.sort()
    backdrop = tuple(border[len(border) // 2][k] for k in range(3))

    def distance(c):
        return max(abs(c[k] - backdrop[k]) for k in range(3))

    exterior = bytearray(w * h)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not exterior[i] and distance(pix[x, y]) <= HANGAR_EDGE_TOLERANCE:
                exterior[i] = 1
                queue.append(i)
    for y in range(1, h - 1):
        for x in (0, w - 1):
            i = y * w + x
            if not exterior[i] and distance(pix[x, y]) <= HANGAR_EDGE_TOLERANCE:
                exterior[i] = 1
                queue.append(i)
    while queue:
        i = queue.popleft()
        x, y = i % w, i // w
        if x and not exterior[i - 1] and distance(pix[x - 1, y]) <= HANGAR_EDGE_TOLERANCE:
            exterior[i - 1] = 1
            queue.append(i - 1)
        if x + 1 < w and not exterior[i + 1] and distance(pix[x + 1, y]) <= HANGAR_EDGE_TOLERANCE:
            exterior[i + 1] = 1
            queue.append(i + 1)
        if y and not exterior[i - w] and distance(pix[x, y - 1]) <= HANGAR_EDGE_TOLERANCE:
            exterior[i - w] = 1
            queue.append(i - w)
        if y + 1 < h and not exterior[i + w] and distance(pix[x, y + 1]) <= HANGAR_EDGE_TOLERANCE:
            exterior[i + w] = 1
            queue.append(i + w)

    out = rgba.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if exterior[i]:
                dst[x, y] = (0, 0, 0, 0)
                continue
            if not any(exterior[ny * w + nx] for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if 0 <= nx < w and 0 <= ny < h):
                continue
            c = pix[x, y]
            # Colour-to-alpha against the sampled uniform backdrop. Bright neutral edge
            # pixels are protected as opaque ivory (teeth/highlights), never erased.
            coverage = max(((backdrop[k] - c[k]) / max(backdrop[k], 1)) if c[k] < backdrop[k]
                           else ((c[k] - backdrop[k]) / max(255 - backdrop[k], 1)) for k in range(3))
            coverage = min(1.0, max(0.0, coverage))
            if min(c) >= 205 and coverage < 0.36:
                continue
            if coverage <= 0.02:
                dst[x, y] = (0, 0, 0, 0)
                continue
            straight = tuple(max(0, min(255, round((c[k] - (1.0 - coverage) * backdrop[k]) / coverage))) for k in range(3))
            dst[x, y] = straight + (round(255 * coverage),)
    return out

def prepare_hangar_dino(root, testing=False):
    """Trim and resample the owner's artistic Dino-Snake as a compact transparent WebP."""
    src = root / "assets_raw" / "ui"
    files = [f for f in src.glob("*") if f.stem.lower() == "hangar_dino" and f.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")]
    if len(files) > 1:
        raise ValueError("Duplicate hangar_dino")
    if files:
        with Image.open(files[0]) as im:
            rgba = ImageOps.exif_transpose(im).convert("RGBA")
        if rgba.getchannel("A").getextrema()[0] == 255:
            rgba = cutout_solid_background(rgba)
    elif testing:
        rgba = Image.new("RGBA", (640, 320), (0, 0, 0, 0))
        ImageDraw.Draw(rgba).rounded_rectangle((40, 30, 600, 290), radius=48, fill=(210, 72, 60, 255), outline=(255, 203, 88, 255), width=8)
        ImageDraw.Draw(rgba).ellipse((280, 100, 360, 180), fill=(59, 220, 255, 255))
    else:
        raise FileNotFoundError(src / "hangar_dino.png")
    bbox = rgba.getchannel("A").getbbox()
    if not bbox:
        raise ValueError("hangar_dino is empty")
    art = rgba.crop(bbox)
    inner_w, inner_h = HANGAR_WIDTH - 2 * HANGAR_PAD, round(art.height * (HANGAR_WIDTH - 2 * HANGAR_PAD) / art.width)
    # Pillow's RGBa resampling premultiplies alpha, so transparent pixels cannot darken or whiten the contour.
    fitted = art.convert("RGBa").resize((inner_w, inner_h), Image.Resampling.LANCZOS).convert("RGBA")
    sprite = Image.new("RGBA", (HANGAR_WIDTH, inner_h + 2 * HANGAR_PAD), (0, 0, 0, 0))
    sprite.paste(fitted, (HANGAR_PAD, HANGAR_PAD))
    # Keep the highest near-lossless quality that fits the strict byte budget. Alpha stays at quality 100.
    for quality in range(96, 39, -1):
        data = BytesIO()
        sprite.save(data, "WEBP", quality=quality, method=6, alpha_quality=100)
        if data.tell() <= HANGAR_MAX_BYTES:
            (root / "assets/ui/hangar_dino.webp").write_bytes(data.getvalue())
            print("hangar_dino.webp", sprite.size, len(data.getvalue()), "bytes", "quality", quality)
            return
    raise ValueError("hangar_dino exceeds 80 KB")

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

def convert(root, testing=False, allow_missing_art=False):
    if (root / "assets_raw").is_dir():
        (root / "assets_raw/.gdignore").touch(exist_ok=True)
    out = root / "assets"
    prepare_ui_art(root, testing, allow_missing_art)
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
    prepare_hangar_dino(root, testing)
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
    parser.add_argument("--ui-art-only", action="store_true", help="Convert only the seventy-six owner illustrations (chests, talents, gear, dinosaurs incl. action poses and 30 Variant-2 animation frames, bosses and crown)")
    parser.add_argument("--allow-missing-art", action="store_true", help="QA only: convert delivered artwork and list missing deliverables without failing")
    args = parser.parse_args()
    if args.test_root and args.test_root.resolve() == ROOT:
        parser.error("Use an isolated fixture directory")
    if args.ui_art_only:
        prepare_ui_art(args.test_root or ROOT, args.test_root is not None, args.allow_missing_art)
    else:
        convert(args.test_root or ROOT, args.test_root is not None, args.allow_missing_art)
