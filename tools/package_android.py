"""Finalize Godot's non-Gradle Android export. Only the unsigned copy changes.

Two release profiles are built from the same code with the same certificate:
  --profile github   -> build/DinoQuantum-v2.5.0-github.apk  (in-app GitHub updates, writes build/version.json)
  --profile rustore  -> build/DinoQuantum-v2.5.0-rustore.apk (no self-update endpoint, RuStore reviews)
  --profile local    -> build/DinoQuantum-v2.5.0.apk
The caller must export the matching project.godot release settings before running this tool.
"""
import argparse
import hashlib
import json
import re
from urllib.parse import urlsplit
import os
from pathlib import Path
import struct
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build"
KEY = Path(os.environ.get("DINO_KEYSTORE", ROOT / "keystore/release.p12"))
EXE = ".exe" if os.name == "nt" else ""
JAVA = Path(os.environ["JAVA_HOME"]) / "bin"
BT = Path(os.environ["ANDROID_HOME"]) / "build-tools/34.0.0"
SIGN = (JAVA / ("java" + EXE), "-jar", BT / "lib/apksigner.jar")

VERSION = "2.5.0"
CODE = 20
TAG = "v" + VERSION
SIGNER_SHA256 = "94ee52201e698ffb7f0a55eb01e2e0f4e79a9e020d928b81d107bd65f57a739a"
PACKAGE = "org.dinoquantum.squad"
DONATE_URL = "https://mamazanuda.ru/dino-snake/"
RELEASES_REPO = "lbb4000-dotcom/dino-quantum-snake"
PROFILES = {
    "local": "DinoQuantum-v2.5.0.apk",
    "github": "DinoQuantum-v2.5.0-github.apk",
    "rustore": "DinoQuantum-v2.5.0-rustore.apk",
}
GITHUB_APK = "DinoQuantum-v2.5.0-github.apk"
GITHUB_MANIFEST_URL = "https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json"
RELEASE_APK_URL = "https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/download/v2.5.0/DinoQuantum-v2.5.0-github.apk"
NOTES = "Полная русская и английская локализация: Авто, Русский или English в Настройках. Свежий взгляд на знакомый отряд!"

def run(*args):
    return subprocess.check_output(args, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                                   encoding="utf-8", errors="replace")

def manifest(blob):
    # Read the resource map, then the typed values of XML start elements.
    data = bytearray(blob)
    attr = {0x0101020c: (21, 24), 0x01010270: (34, 34), 0x0101001e: (11, 6)}
    offset = 8
    ids = ()
    while offset < len(data):
        kind, head, size = struct.unpack_from("<HHI", data, offset)
        if size < 8 or offset + size > len(data):
            raise ValueError("Malformed AXML")
        if kind == 0x180:
            ids = struct.unpack_from(f"<{(size-head)//4}I", data, offset + head)
        if kind == 0x102:
            ext = offset + head
            start, width, count = struct.unpack_from("<HHH", data, ext + 8)
            for i in range(count):
                pos = ext + start + width*i
                n = struct.unpack_from("<I", data, pos + 4)[0]
                if n >= len(ids) or ids[n] not in attr:
                    continue
                old, new = attr.pop(ids[n])
                if data[pos+15] != 16 or struct.unpack_from("<I", data, pos+16)[0] != old:
                    raise ValueError("Unexpected Android template. Review export settings.")
                struct.pack_into("<I", data, pos+16, new)
        offset += size
    if attr:
        raise ValueError(f"Missing Android attributes {attr}")
    return data

def release_url(config, key):
    match = re.search(r'(?m)^%s="([^"]*)"\s*$' % re.escape(key), config)
    if not match:
        raise ValueError("Missing release setting %s" % key)
    return match.group(1)

def strict_https(url):
    if len(url) > 2048 or any(ch in url for ch in "\\#\r\n\t ") or url.count("://") != 1:
        return False
    parsed = urlsplit(url)
    return parsed.scheme == "https" and bool(parsed.hostname) and not parsed.username and not parsed.password and not parsed.fragment

def endpoints(config, profile):
    """Check the release endpoints embedded in project.godot against the build profile."""
    channel = release_url(config, "store_channel")
    manifest_url = release_url(config, "manifest_url")
    donate_url = release_url(config, "donate_url")
    if donate_url not in ("", DONATE_URL):
        raise ValueError("donate_url must be empty or https://mamazanuda.ru/dino-snake/")
    if donate_url:
        parsed = urlsplit(donate_url)
        if parsed.scheme != "https" or parsed.netloc != "mamazanuda.ru" or parsed.path != "/dino-snake/" or parsed.username or parsed.password or parsed.query or parsed.fragment:
            raise ValueError("Unexpected donate URL")
    if profile == "github":
        if channel != "github" or not manifest_url or not strict_https(manifest_url):
            raise ValueError("github profile requires store_channel=github and a non-empty strict HTTPS manifest_url")
    elif profile == "rustore":
        if channel != "rustore" or manifest_url != "":
            raise ValueError("rustore profile requires store_channel=rustore and manifest_url=\"\"")
    elif channel not in ("github", "rustore") or (manifest_url and not strict_https(manifest_url)):
        raise ValueError("local profile requires store_channel github/rustore and an empty or strict HTTPS manifest_url")
    return channel, manifest_url, donate_url

def github_release_url():
    """Direct GitHub Release asset URL written to version.json (may be overridden only by another GitHub release URL with the exact asset name)."""
    url = os.environ.get("RELEASE_APK_URL", "").strip() or RELEASE_APK_URL
    parsed = urlsplit(url)
    parts = parsed.path.split("/")
    if (not strict_https(url) or parsed.hostname != "github.com" or parsed.query or parsed.port or len(parts) != 7
            or not parts[1] or not parts[2] or parts[3:] != ["releases", "download", TAG, GITHUB_APK]):
        raise ValueError("RELEASE_APK_URL must be https://github.com/<owner>/<repo>/releases/download/%s/%s" % (TAG, GITHUB_APK))
    return url

def verify(path, profile):
    proof = run(*SIGN, "verify", "--verbose", "--print-certs", path)
    if SIGNER_SHA256 not in proof:
        raise ValueError("S1 certificate mismatch")
    print("\n".join(line for line in proof.splitlines() if "scheme" in line or "certificate SHA-256" in line))
    tree = run(BT / ("aapt" + EXE), "dump", "xmltree", path, "AndroidManifest.xml")
    for key in ["minSdkVersion(0x0101020c)=(type 0x10)0x18",
                "targetSdkVersion(0x01010270)=(type 0x10)0x22",
                "screenOrientation(0x0101001e)=(type 0x10)0x6",
                "glEsVersion(0x01010281)=(type 0x11)0x30000"]:
        if key not in tree:
            raise ValueError(key)
        print(key)
    if tree.count("E: uses-permission") != 2 or any(
        f'"android.permission.{name}"' not in tree for name in ("VIBRATE", "INTERNET")
    ):
        raise ValueError("Unexpected permissions")
    badging = run(BT / ("aapt" + EXE), "dump", "badging", path)
    if any(field not in badging for field in (f"versionCode='{CODE}'", f"versionName='{VERSION}'", f"name='{PACKAGE}'")):
        raise ValueError("Unexpected release version or package")
    run(BT / ("zipalign" + EXE), "-c", "4", path)
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        abis = {n.split("/")[1] for n in names if n.startswith("lib/")}
        if abis != {"arm64-v8a", "armeabi-v7a"} or z.testzip():
            raise ValueError("ABI / CRC")
        if any(s in n.lower() for n in names for s in ("assets_raw", ".jpg", ".jpeg", "keystore", ".p12", "assets/tests/", "assets/tools/")):
            raise ValueError("Unexpected private or test files")
        pictures = "artem_hero tema_shield tihomir yana doctor_ekaterina professor_irina villain_leonid app_emblem credits_duo".split()
        scenes = "scene_01_base_hub scene_02_prologue_morning scene_03_prologue_invasion scene_04_prologue_launch scene_05_season2_lava scene_06_season3_ice scene_07_season45_storm_citadel scene_08_finale_tea scene_09_prologue_irina scene_10_prologue_alarm".split()
        brand = "mamazanuda_logo".split()
        music = "menu jungle lava ice storm boss final_boss credits start fail hub".split()
        jingles = "jingle_victory jingle_boss_win jingle_chest_legend jingle_fail".split()
        for stem in pictures:
            if not any("/"+stem+".webp-" in n and n.endswith(".ctex") for n in names):
                raise ValueError(stem)
        for stem in scenes + brand:
            if not any("/"+stem+".webp-" in n and n.endswith(".ctex") for n in names):
                raise ValueError(stem)
        for stem in music:
            track = f"bgm_{stem}.ogg"
            if "assets/assets/audio/music/"+track+".import" not in names or not any("/"+track+"-" in n and n.endswith(".oggvorbisstr") for n in names):
                raise ValueError(track)
        for stem in jingles:
            track = f"{stem}.ogg"
            if "assets/assets/audio/music/"+track+".import" not in names or not any("/"+track+"-" in n and n.endswith(".oggvorbisstr") for n in names):
                raise ValueError(track)
        if sum(n.endswith(".sample") for n in names)!=24:
            raise ValueError("SFX count")
        webp_present = sum(1 for stem in pictures + scenes + brand if any("/"+stem+".webp-" in n and n.endswith(".ctex") for n in names))
        ogg_present = sum(1 for stem in ["bgm_"+s for s in music]+jingles if any("/"+stem+".ogg-" in n and n.endswith(".oggvorbisstr") for n in names))
        if webp_present != 20 or ogg_present != 15:
            raise ValueError("WebP/OGG count")
    if path.stat().st_size > 150_000_000:
        raise ValueError("APK too large")
    if len(pictures) + len(scenes) + len(brand) != 20:
        raise ValueError("WebP total")
    config = (ROOT / "project.godot").read_text(encoding="utf-8")
    channel, manifest_url, donate_url = endpoints(config, profile)
    print("CRC, zipalign, ARM32 + ARM64, 20 WebP, 15 OGG, 24 WAV, VIBRATE + INTERNET only, no raw files, safe endpoints: OK")
    print("profile=%s store_channel=%s manifest_url=%s donate_url=%s" % (profile, channel, manifest_url or '""', donate_url or '""'))
    print("bytes", path.stat().st_size, "SHA256", hashlib.sha256(path.read_bytes()).hexdigest())

def main():
    parser = argparse.ArgumentParser(description="Sign and verify a DinoQuantum Android release profile.")
    parser.add_argument("--profile", choices=tuple(PROFILES), default="local", help="distribution profile (default: local)")
    args = parser.parse_args()
    profile = args.profile
    apk = OUT / PROFILES[profile]
    with zipfile.ZipFile(OUT/"unsigned.apk") as src, zipfile.ZipFile(OUT/"api24.apk", "w") as dst:
        for info in src.infolist():
            content = src.read(info)
            if info.filename == "AndroidManifest.xml":
                content = manifest(content)
            dst.writestr(info, content)
    aligned = OUT / "aligned.apk"
    run(BT / ("zipalign" + EXE), "-f", "4", OUT / "api24.apk", aligned)
    if not KEY.exists():
        if (OUT/"DinoQuantum-S1.apk").exists() or apk.exists() or os.environ.get("DINO_FIRST_BUILD") != "yes":
            raise RuntimeError("Restore the release keystore")
        run(JAVA / ("keytool" + EXE), "-genkeypair", "-alias", "squad", "-keyalg", "RSA",
            "-keysize", "3072", "-validity", "15000", "-storetype", "PKCS12",
            "-keystore", KEY, "-storepass:env", "DINO_PASS", "-dname", "CN=Quantum Dino Squad")
    candidate = OUT / "candidate.apk"
    run(*SIGN, "sign", "--ks", KEY, "--ks-key-alias", "squad", "--ks-pass", "env:DINO_PASS",
        "--v4-signing-enabled", "false", "--out", candidate, aligned)
    verify(candidate, profile)
    if profile == "github":
        release = {"version": VERSION, "version_code": CODE, "apk_url": github_release_url(),
                   "sha256": hashlib.sha256(candidate.read_bytes()).hexdigest(), "notes": NOTES}
        draft = OUT / "version.json.tmp"
        draft.write_text(json.dumps(release, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        candidate.replace(apk)
        draft.replace(OUT / "version.json")
        if hashlib.sha256(apk.read_bytes()).hexdigest() != release["sha256"]:
            raise RuntimeError("version.json digest differs from GitHub APK")
        print("version.json version=%s version_code=%s apk_url=%s sha256=%s" % (release["version"], release["version_code"], release["apk_url"], release["sha256"]))
    else:
        candidate.replace(apk)
    print("signed APK", apk.name, apk.stat().st_size)

if __name__ == "__main__":
    main()
