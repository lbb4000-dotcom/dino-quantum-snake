"""Finalize Godot's non-Gradle Android export. Only the unsigned copy changes.

Two release profiles are built from the same code with the same certificate:
  --profile github   -> build/DinoQuantum-v2.6.0-github.apk  (in-app updates from the manifest, writes build/version.json)
  --profile rustore  -> build/DinoQuantum-v2.6.0-rustore.apk (same manifest check, updates open strictly RUSTORE_URL, never APK)
  --profile local    -> build/DinoQuantum-v2.6.0.apk
Both release profiles embed the same two HTTPS manifest endpoints: the fast RF mirror is primary
and the GitHub Releases manifest is the automatic fallback. The caller must export the matching
project.godot release settings before running this tool.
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

VERSION = "2.6.0"
CODE = 21
TAG = "v" + VERSION
SIGNER_SHA256 = "94ee52201e698ffb7f0a55eb01e2e0f4e79a9e020d928b81d107bd65f57a739a"
PACKAGE = "org.dinoquantum.squad"
DONATE_URL = "https://mamazanuda.ru/dino-snake/"
RELEASES_REPO = "lbb4000-dotcom/dino-quantum-snake"
PROFILES = {
    "local": "DinoQuantum-v2.6.0.apk",
    "github": "DinoQuantum-v2.6.0-github.apk",
    "rustore": "DinoQuantum-v2.6.0-rustore.apk",
}
GITHUB_APK = "DinoQuantum-v2.6.0-github.apk"
PRIMARY_MANIFEST_URL = "https://mamazanuda.ru/dino-snake/version.json"
GITHUB_MANIFEST_URL = "https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json"
RUSTORE_URL = "https://www.rustore.ru/catalog/app/org.dinoquantum.squad"
RELEASE_APK_URL = "https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/download/v2.6.0/DinoQuantum-v2.6.0-github.apk"
NOTES = "Иллюстрированная Дино-База с 10 динозаврами и живой парк у водопада стали ещё ярче! Открывай полноэкранный интерактивный Парк Динозавров: дотронься до любимца — и он ответит живой покадровой анимацией, а Артём и профессор Ирина расскажут о нём. На Карте биомов тебя ждут 5 боссов Кампании, а в бою и наградах — Квантовый Турнир. Прокачивай питомцев в RPG-Ангаре, коллекционируй награды и бейджи. Тихая проверка обновлений подскажет, когда выйдет новая версия. В канале RuStore обновления открываются строго в магазине."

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
    """Check the release endpoints embedded in project.godot against the build profile.

    Both release channels check the same manifests: the fast RF mirror first and the GitHub
    Releases copy as automatic fallback. Only strict HTTPS URLs without credentials are accepted.
    The RuStore profile deliberately has no APK download endpoint: its update button opens
    RUSTORE_URL inside the store, so a self-update APK URL is never embedded for that channel.
    """
    channel = release_url(config, "store_channel")
    manifest_url = release_url(config, "manifest_url")
    fallback_url = release_url(config, "fallback_manifest_url")
    donate_url = release_url(config, "donate_url")
    if donate_url not in ("", DONATE_URL):
        raise ValueError("donate_url must be empty or https://mamazanuda.ru/dino-snake/")
    if donate_url:
        parsed = urlsplit(donate_url)
        if parsed.scheme != "https" or parsed.netloc != "mamazanuda.ru" or parsed.path != "/dino-snake/" or parsed.username or parsed.password or parsed.query or parsed.fragment:
            raise ValueError("Unexpected donate URL")
    if profile in ("github", "rustore"):
        if channel != profile:
            raise ValueError("%s profile requires store_channel=%s" % (profile, profile))
        if not strict_https(manifest_url) or manifest_url != PRIMARY_MANIFEST_URL:
            raise ValueError("%s profile requires strict HTTPS primary manifest_url=%s" % (profile, PRIMARY_MANIFEST_URL))
        if not strict_https(fallback_url) or fallback_url != GITHUB_MANIFEST_URL:
            raise ValueError("%s profile requires strict HTTPS fallback_manifest_url=%s" % (profile, GITHUB_MANIFEST_URL))
        if channel == "rustore" and GITHUB_APK in (manifest_url, fallback_url):
            raise ValueError("rustore profile must never embed an APK download URL")
    elif channel not in ("github", "rustore") or (manifest_url and not strict_https(manifest_url)) or (fallback_url and not strict_https(fallback_url)):
        raise ValueError("local profile requires store_channel github/rustore and empty or strict HTTPS manifest URLs")
    return channel, manifest_url, fallback_url, donate_url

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
        pictures = ("artem_hero tema_shield tihomir yana doctor_ekaterina professor_irina villain_leonid app_emblem credits_duo hangar_dino "
                    "chest_common chest_gold talent_0_length talent_1_dash talent_2_magnet talent_3_charge talent_4_guard talent_5_coins "
                    "gear_00_fangs gear_01_cryo gear_02_blade gear_03_carbon gear_04_ankylo gear_05_aegis "
                    "gear_06_raptor gear_07_turbine gear_08_supernova gear_09_greed gear_10_magnet gear_11_metatron "
                    "dino_00_raptor dino_01_spino dino_02_mosa dino_03_ptera dino_04_trex "
                    "dino_05_trice dino_06_ankylo dino_07_stego dino_08_brachio dino_09_diplo "
                    "dino_00_raptor_action dino_01_spino_action dino_02_mosa_action dino_03_ptera_action dino_04_trex_action "
                    "dino_05_trice_action dino_06_ankylo_action dino_07_stego_action dino_08_brachio_action dino_09_diplo_action "
                    "dino_00_raptor_walk1 dino_00_raptor_walk2 dino_00_raptor_trans "
                    "dino_01_spino_walk1 dino_01_spino_walk2 dino_01_spino_trans "
                    "dino_04_trex_walk1 dino_04_trex_walk2 dino_04_trex_trans "
                    "dino_05_trice_walk1 dino_05_trice_walk2 dino_05_trice_trans "
                    "dino_06_ankylo_walk1 dino_06_ankylo_walk2 dino_06_ankylo_trans "
                    "dino_07_stego_walk1 dino_07_stego_walk2 dino_07_stego_trans "
                    "dino_08_brachio_walk1 dino_08_brachio_walk2 dino_08_brachio_trans "
                    "dino_09_diplo_walk1 dino_09_diplo_walk2 dino_09_diplo_trans "
                    "dino_02_mosa_swim dino_02_mosa_peak dino_02_mosa_splash_dive "
                    "dino_03_ptera_takeoff dino_03_ptera_flight_up dino_03_ptera_flight_down "
                    "boss_0_raptor boss_1_spino boss_2_mosa boss_3_ptera boss_4_rex arena_crown").split()
        scenes = "scene_01_base_hub scene_02_prologue_morning scene_03_prologue_invasion scene_04_prologue_launch scene_05_season2_lava scene_06_season3_ice scene_07_season45_storm_citadel scene_08_finale_tea scene_09_prologue_irina scene_10_prologue_alarm scene_11_dino_park".split()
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
        if sum(n.endswith(".sample") for n in names)!=27:
            raise ValueError("SFX count")
        webp_present = sum(1 for stem in pictures + scenes + brand if any("/"+stem+".webp-" in n and n.endswith(".ctex") for n in names))
        ogg_present = sum(1 for stem in ["bgm_"+s for s in music]+jingles if any("/"+stem+".ogg-" in n and n.endswith(".oggvorbisstr") for n in names))
        if webp_present != 98 or ogg_present != 15:
            raise ValueError("WebP/OGG count")
    if path.stat().st_size > 150_000_000:
        raise ValueError("APK too large")
    if len(pictures) + len(scenes) + len(brand) != 98:
        raise ValueError("WebP total")
    config = (ROOT / "project.godot").read_text(encoding="utf-8")
    channel, manifest_url, fallback_url, donate_url = endpoints(config, profile)
    if profile == "rustore":
        print("RuStore update route: manual and silent checks use the manifests; update action opens only %s, never apk_url or a downloaded APK" % RUSTORE_URL)
    print("CRC, zipalign, ARM32 + ARM64, 98 WebP, 15 OGG, 27 WAV, VIBRATE + INTERNET only, no raw files, safe endpoints: OK")
    print("profile=%s store_channel=%s manifest_url=%s fallback_manifest_url=%s donate_url=%s" % (profile, channel, manifest_url or '""', fallback_url or '""', donate_url or '""'))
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
