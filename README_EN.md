🇬🇧 English | 🇷🇺 [Русский](README.md)

# Quantum Dino-Snake: Artem's Squad

A free, ad-free family game for Android and PC. A squad of heroes and quantum dinosaur-snakes stands against the techno-snakes of Techno-Genius Leonid: steer your snake around the arena, collect crystals, grow, defeat enemies and bosses, rescue dinosaurs and bring the squad together.

Built with **Godot 4.4.1** (GDScript, GL Compatibility renderer, 60 FPS). This repository contains the source code, scenes, shaders, tests and prepared game assets. Original illustration sources, signing keys and local build artifacts are not included in Git.

## What's inside

- A story-driven Prologue, the Campaign, final credits and a heartwarming finale for the whole family.
- **Full bilingual localization.** Every screen, comic panel, radio line, Base phrase and tutorial is available in Russian and natural English. On first launch the game follows your device language automatically; you can also choose **Auto / Русский / English** manually under **Main Menu → Settings → Language / Язык**. The language switch is available in the main menu; during a battle pause it is intentionally locked to keep the fight stable.
- A growing snake that collects crystals and energy, dashes, unleashes Mega Power and picks up perks.
- Guardians, bosses, Titan Mode and the Free Arena with bots.
- The Arsenal: Snout, Armor, Tail and Core; upgrades, merges, chests and skins.
- Dino Base: rescued dinosaurs grant permanent bonuses and can join you as battle companions. The Base has 15 live reconstruction tasks.
- Pilot profile: 12 medals, stars, cups, Yana's Album and family-friendly difficulty settings.
- Two store profiles from one codebase: the GitHub build checks its own signed update manifest, while the RuStore build leaves updates to the store.

## Five seasons

| Season | Biome | Mood |
|---|---|---|
| 1 | Quantum Jungle | Leonid's berry hunt through lush green jungle |
| 2 | Lava Canyon | A field kitchen by the volcano and rivers of fire |
| 3 | Ice Ridge | Ice fishing and slippery racing lines |
| 4 | Storm Valley | Mushroom recon beneath rolling thunder |
| 5 | Leonid's Citadel | The secret clearing and the decisive battle |

Each season has its own biome and 6 stages: **30 stages**, **90 stars**, bosses, rare rewards and story details that unlock along the way. A finale, credits and a return to the Base where loved ones are waiting await at the end.

## Controls

**Phone and tablet (touch).** Drag your finger across the left side of the play area (left of centre) and the snake smoothly takes the direction of that drag. The lower right has **DASH** (spend energy to accelerate) and **MEGA POWER** (a powerful ability once the gauge is full). Pause is at the upper right; battle settings open beside it. The system Back button returns from screens without destroying your run.

**Keyboard and mouse on PC.**

- `W`, `A`, `S`, `D` — direction; `Space` — dash.
- `E` or right mouse button — Mega Power.
- Mouse: hold the left button and move the cursor to steer; moving without holding also guides the snake smoothly toward the pointer.
- `P` — pause, `Esc` — back, `Tab` — toggle tap steering (pull-from-centre mode).

Outside battle, simply tap or click buttons. On Pilot, Rewards, Stars, Hangar and Dino Base, open cards and claim your prizes.

## Download and support

- **GitHub Releases:** [github.com/lbb4000-dotcom/dino-quantum-snake/releases](https://github.com/lbb4000-dotcom/dino-quantum-snake/releases). Official APKs are built from the same source, signed with the same certificate and verified by the SHA-256 digest in the update manifest.
- **Project support page:** [mamazanuda.ru/dino-snake](https://mamazanuda.ru/dino-snake/). This is a voluntary "ice cream for Artem" contribution toward development, not a purchase or subscription. The game is completely free: supporting it unlocks nothing and obliges you to nothing.
- **Website:** [mamazanuda.ru](https://mamazanuda.ru).

The RuStore build contains no update-check URL and never offers to download an APK from a browser: updates arrive through the store. The GitHub build checks the update manifest and allows up to four strict HTTPS redirects with a four-second timeout; always only a verified SHA-256 archive will be accepted.

## Building from source

You need **Godot 4.4.1** with official Android export templates, **JDK 17**, the **Android SDK** with `platforms;android-34` and `build-tools;34.0.0`, and Python 3 with Pillow for asset and packaging tools. Godot's standard Android platform requirements apply.

### Godot Editor

Open `project.godot` in Godot 4.4.1, choose Android in the export presets and install your own templates/signing key in the editor settings. For your own unofficial build, Godot's automatic debug signature is fine. Such a build cannot update the official installed version in place, because the certificates differ.

### Two release profiles

Both profiles are built from the same code and signed with the same certificate.

| Profile | Output APK | `store_channel` | `manifest_url` | Purpose |
|---|---|---|---|---|
| `github` | `DinoQuantum-v2.5.0-github.apk` + `version.json` | `github` | strict HTTPS URL of the release's `version.json` | GitHub Releases, built-in update check |
| `rustore` | `DinoQuantum-v2.5.0-rustore.apk` | `rustore` | empty | RuStore: the update button is hidden and clicks in its area are ignored |
| `local` | `DinoQuantum-v2.5.0.apk` | from `project.godot` | empty or strict HTTPS | local build, does not write `version.json` |

The source `project.godot` contains `store_channel="github"` and `manifest_url=""` by default. The builder substitutes the values for each export profile.

**Windows PowerShell.** `tools/build.ps1` is a portable build script. It looks for Godot 4.4.1, JDK 17 and the Android SDK in the `DinoQuantumKit` folder (by default `%LOCALAPPDATA%\DinoQuantumKit`; override with `-Kit` or `DINO_KIT`) or takes explicit paths from `-Godot`, `-Python`, `JAVA_HOME`, `ANDROID_HOME`. Python is found in `PATH` or supplied through `DINO_PYTHON` / `-Python`. No personal directory names are hard-coded.

```powershell
# one profile: local (default), github or rustore
.\tools\build.ps1 -Profile local -FirstBuild

# both release APKs in one run; project.godot is always restored in finally
.\tools\build.ps1 -Profile all
```

`-Profile all` builds `github`, then `rustore`. The original `project.godot` is restored even on failure. `-FirstBuild` is only for the very first run with your own new key: the script creates a local `keystore/release.p12` and a Windows-protected password. Official signing needs your own release key (`keystore/release.p12` or `DINO_KEYSTORE`) and its password in `keystore/pass.dpapi`; neither is committed. Without your own key, use a manual export from Godot.

**Linux/macOS or manual build.** Export the Android preset to `build/unsigned.apk` with the required `[release]` values, then sign and validate the profile with the packager:

```bash
export JAVA_HOME=/path/to/jdk-17
export ANDROID_HOME=/path/to/android-sdk
export DINO_PASS='...'          # release key password, local environment only
export DINO_KEYSTORE=/path/to/release.p12
python3 tools/package_android.py --profile github   # or rustore / local
```

Without modifying the unsigned APK bytes, the packager fixes the package/version names in the binary manifest, aligns to 4 bytes, signs with v2+v3 schemes, verifies the certificate, zipalign, CRC, ARM32+ARM64 only, `INTERNET` and `VIBRATE` only, 20 WebP, 15 OGG and 24 WAV assets, the size ceiling and the selected profile's endpoints. For `github` it writes `build/version.json` with the GitHub Release URL for version 2.5.0 and the SHA-256 of that exact GitHub APK. `rustore` and `local` do not write an update manifest.

### GitHub Actions

Workflow `.github/workflows/build-android.yml` runs manually or on a pushed `v2.5.0` tag. In one run it:

1. configures the `github` profile, imports the project, runs the automated tests and exports the first APK;
2. signs it and creates `build/version.json`;
3. switches `project.godot` to the `rustore` profile, exports and signs the second APK with the same key;
4. uploads `DinoQuantum-v2.5.0-github.apk`, `DinoQuantum-v2.5.0-rustore.apk` and `version.json` as artifacts;
5. on a `v*` tag, publishes only `DinoQuantum-<tag>-github.apk` and `version.json` to GitHub Releases. The built-in update URL and the filename in the manifest match the published APK.

Automated builds need repository secrets `RELEASE_KEYSTORE_B64` (base64 PKCS#12) and `RELEASE_KEYSTORE_PASS`, plus variables `UPDATE_MANIFEST_URL` (for the official repository: `https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json`) and `DONATE_URL` (empty or `https://mamazanuda.ru/dino-snake/`). Without a valid `UPDATE_MANIFEST_URL`, the `github` profile deliberately refuses to build. Keys and passwords are never committed. The official Godot 4.4.1 template archive is verified with `sha512sum --check`.

### Icons and assets

`tools/prepare_assets.py` assembles scenes, portraits, the emblem and launcher icons. The inner round emblem (`assets/ui/app_emblem.webp`, `assets/ui/boot.png`) is built from `assets_raw/emblem/app_emblem.*` and used on the splash and creator profile. The launcher icon is built separately from `assets_raw/emblem/app_icon.(png|jpg|jpeg|webp)`: `assets/icons/main.png` 192×192, a solid `background.png` 432×432 in the averaged source-edge colour, an opaque adaptive `foreground.png` 432×432 with the artwork in the central 72.2% safe zone and seamless radial edge-pixel extension, plus `build/rustore-icon-512.png` 512×512 with square corners. Raw sources are not included in the public repository; without them the script stops, while `--test-root` in a temporary folder creates only synthetic stubs for tool checks.

## Project layout

| Path | Contents |
|---|---|
| `src/` | GDScript: battle, menus, profile, updates, audio, localization (`loc.gd`, `loc_en.gd`) |
| `assets/` | Prepared icons, scenes, portraits, music, sounds, SVG font atlases |
| `tests/` | PC regression/localization tests and compiled-APK E2E and migration drivers |
| `tools/` | Asset preparation, building and Android packaging |
| `.github/workflows/` | Automatic build of both profiles and GitHub Release |

## Legal Notice and Disclaimer

- **Quantum Dino-Snake: Artem's Squad** is an **independent non-commercial project**, created by its authors and family for children and parents.
- The project is **not affiliated with, sponsored by or endorsed by any third-party rights holder**.
- **All characters and events are fictional.** Any resemblance to real people, organizations or events is **purely coincidental**.
- **Content was created by the authors using digital tools and AI**, including illustrations, text, audio and program code.
- The game and source code are provided **"as is"**, without warranty of fitness for a particular purpose. The authors are not responsible for possible device failures, loss of local saves or consequences of using unofficial builds.
- The support page is a voluntary contribution to the authors. Payments are processed by the payment provider on a separate website; the application stores no payment data.

The source code is distributed under the **MIT** license (see [LICENSE](LICENSE)). Copyrighted illustrations, music, sounds, logos, the game name, characters and other game materials **are not covered by the MIT license** and may not be commercially re-released or resold without the authors' written permission. Please respect the authors' work and do not use the game or its materials for disinformation, deceiving children or any unlawful purpose.
