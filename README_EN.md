🇬🇧 English | 🇷🇺 [Русский](README.md)

# Quantum Dino-Snake: Artem's Squad

A free, ad-free family game for Android and PC. A squad of heroes and quantum dinosaur-snakes stands against the techno-snakes of Techno-Genius Leonid: steer your snake around the arena, collect crystals, grow, defeat enemies and bosses, rescue dinosaurs and bring the squad together.

Built with **Godot 4.4.1** (GDScript, GL Compatibility renderer, 60 FPS). This repository contains the source code, scenes, shaders, tests and prepared game assets. Original illustration sources, signing keys and local build artifacts are not included in Git. Current release: **2.6.0** (versionCode 21) with Russian and English localization, the Quantum Tournament, the upgraded Hangar and allocation-free battle effects.

## What's inside

- A story-driven Prologue, the Campaign, final credits and a heartwarming finale for the whole family. The Prologue can be replayed from the Season Map, About and Yana's Album; after finishing or skipping it, the game returns to the screen it was opened from.
- **Full bilingual localization.** Every screen, comic panel, radio line, Base phrase and tutorial is available in Russian and natural English. On first launch the game follows your device language automatically; you can also choose **Auto / Русский / English** manually under **Main Menu → Settings → Language / Язык**. The language switch is available in the main menu; during a battle pause it is intentionally locked to keep the fight stable.
- A growing snake that collects crystals and energy, dashes, unleashes Mega Power and picks up perks.
- Guardians, bosses, Titan Mode and the **Quantum Tournament** on the Free Arena: 15 snakes, five biomes and three phases — RUSH, CUT and FINAL. The arena ring closes in, bots are eliminated and the strongest survivor earns the Arena Champion title and crown. A win pays coins, cups and XP; every third consecutive win grants a bonus key, while a defeat resets the streak.
- The upgraded **Hangar**: an RPG workshop with a large Dino-Snake schematic and four slots (Snout, Armor, Tail, Core). Click a module or really drag it with the mouse or a finger onto the matching snake slot; hints show what will be equipped, replaced or removed. Chests, talents, skins and rewards live next door. The schematic is redrawn as an angular red-gold T-Rex with no cartoon lips or worm: the active skin drives the main colour, a cyan energy crest runs along the neck and back, a gold jaw plate and white teeth read clearly in profile, and two-segment engineering callouts with double-ring socket markers are drawn above the silhouette to the armour, snout, tail and chest reactor.
- **Floating battle texts** over the arena: "TAIL CUT!", "CHOMP!", "RING ×2!", "−1 ARMOR!", "SHATTER!", "TURRET DOWN!", "COURIER! +25!", "TREASURE!", "LEVEL UP!" and "ELIMINATED!". A fixed pool of 16 pre-created labels creates no nodes and performs zero allocations in battle.
- Atmospheric backgrounds for secondary menu screens: the laboratory, the island panorama and the current biome under a dense dark-navy veil. Only one background is loaded lazily at a time and it is released when a battle starts. The Hangar uses the calm island-and-laboratory panorama under the deeper navy veil; the alarming scene with the frightened face has been removed.
- The Arsenal: Snout, Armor, Tail and Core; upgrades, merges, chests and skins.
- Dino Base: rescued dinosaurs grant permanent bonuses and can join you as battle companions. The Base has 15 live reconstruction tasks.
- Pilot profile: 12 medals, stars, cups, Yana's Album and family-friendly difficulty settings. Rewards now live on two upper tabs: Cup Road and Star Chests.
- Two store profiles from one codebase: both the GitHub build and the RuStore build can check for updates quietly, but they deliver them differently.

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

**Quiet updates.** The first time the Base home screen is shown (after the prologue and never during battle) the game quietly checks `version.json` once per launch: first the fast mamazanuda.ru server, then the GitHub Releases fallback mirror if the primary fails. Requests wait up to 12 seconds, allow up to four strict HTTPS redirects and make one automatic retry after a timeout or disconnect. If the network is down or the version is current, the player sees nothing and the game keeps working offline. When a newer build exists, a gold pill "UPDATE vX.Y.Z ›" and a badge on the project lead button appear on the home screen; tapping the pill opens the update window at once. The same window can be opened manually with CHECK UPDATES.

- The **GitHub build** offers DOWNLOAD UPDATE: on Android the APK link opens in the browser, on PC the file is downloaded and verified by SHA-256.
- The **RuStore build** checks the same two manifests, but its button "OPEN RUSTORE ›" opens strictly the store page [rustore.ru/catalog/app/org.dinoquantum.squad](https://www.rustore.ru/catalog/app/org.dinoquantum.squad). It never opens the direct APK URL and never downloads an APK: RuStore delivers the update.

## Building from source

You need **Godot 4.4.1** with official Android export templates, **JDK 17**, the **Android SDK** with `platforms;android-34` and `build-tools;34.0.0`, and Python 3 with Pillow for asset and packaging tools. Godot's standard Android platform requirements apply.

### Godot Editor

Open `project.godot` in Godot 4.4.1, choose Android in the export presets and install your own templates/signing key in the editor settings. For your own unofficial build, Godot's automatic debug signature is fine. Such a build cannot update the official installed version in place, because the certificates differ.

### Two release profiles

Both profiles are built from the same code and signed with the same certificate.

| Profile | Output APK | `store_channel` | `manifest_url` (primary) | `fallback_manifest_url` (backup) | Purpose |
|---|---|---|---|---|---|
| `github` | `DinoQuantum-v2.6.0-github.apk` + `version.json` | `github` | `https://mamazanuda.ru/dino-snake/version.json` | `https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json` | GitHub Releases, quiet check and SHA-256 verified APK download |
| `rustore` | `DinoQuantum-v2.6.0-rustore.apk` | `rustore` | `https://mamazanuda.ru/dino-snake/version.json` | `https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json` | RuStore: quiet and manual checks, the button opens only the RuStore page, no APK download |
| `local` | `DinoQuantum-v2.6.0.apk` | from `project.godot` | empty or strict HTTPS | empty or strict HTTPS | local build, does not write `version.json` |

The source `project.godot` contains `store_channel="github"`, `manifest_url=""` and `fallback_manifest_url=""` by default. The builder substitutes both mirrors for every release profile. While the file on mamazanuda.ru is not published yet, the primary URL fails and the game automatically switches to the GitHub fallback without rebuilding the APK.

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

Without modifying the unsigned APK bytes, the packager fixes the package/version names in the binary manifest, aligns to 4 bytes, signs with v2+v3 schemes, verifies the certificate, zipalign, CRC, ARM32+ARM64 only, `INTERNET` and `VIBRATE` only, 20 WebP, 15 OGG and 24 WAV assets, the size ceiling and the selected profile's endpoints. Both release profiles are checked for strict HTTPS manifest mirrors: the fast server as primary and GitHub Releases as fallback. For `github` it writes `build/version.json` with the GitHub Release URL for version 2.6.0 and the SHA-256 of that exact GitHub APK. `rustore` and `local` do not write an update manifest, and the RuStore build embeds no direct APK download URL.

### GitHub Actions

Workflow `.github/workflows/build-android.yml` runs manually or on a pushed `v2.6.0` tag. In one run it:

1. configures the `github` profile with the mamazanuda.ru primary mirror and the GitHub Releases fallback, imports the project, runs the automated tests and exports the first APK;
2. signs it and creates `build/version.json`;
3. switches `project.godot` to the `rustore` profile with the same pair of manifest URLs, exports and signs the second APK with the same key;
4. uploads `DinoQuantum-v2.6.0-github.apk`, `DinoQuantum-v2.6.0-rustore.apk` and `version.json` as artifacts;
5. on a `v*` tag, publishes only `DinoQuantum-<tag>-github.apk` and `version.json` to GitHub Releases. The built-in update URL and the filename in the manifest match the published APK.

Automated builds need repository secrets `RELEASE_KEYSTORE_B64` (base64 PKCS#12) and `RELEASE_KEYSTORE_PASS`, plus optional variables `UPDATE_MANIFEST_URL` and `DONATE_URL` (empty or `https://mamazanuda.ru/dino-snake/`). No new mandatory repository variable is required: if the existing `UPDATE_MANIFEST_URL` already points to the GitHub manifest, the workflow uses it as the fallback mirror while mamazanuda.ru is the primary URL; if it points to mamazanuda.ru, the roles are kept as given. An empty or unknown value falls back to the built-in pair. Keys and passwords are never committed. The official Godot 4.4.1 template archive is verified with `sha512sum --check`.

### Icons and assets

`tools/prepare_assets.py` assembles scenes, portraits, the emblem and launcher icons. The inner round emblem (`assets/ui/app_emblem.webp`, `assets/ui/boot.png`) is built from `assets_raw/emblem/app_emblem.*` and used on the splash and creator profile. The launcher icon is built separately from `assets_raw/emblem/app_icon.(png|jpg|jpeg|webp)`. Version 2.6.0 rebuilds all four icons from the new `app_icon.jpeg`: `assets/icons/main.png` 192×192, a solid emerald-teal `background.png` 432×432 in the averaged source-edge colour (#27978E), an opaque adaptive `foreground.png` 432×432 with the artwork in the central 72.2% safe zone and seamless radial edge-pixel extension without any glow in the open mouth, plus `build/rustore-icon-512.png` 512×512 with square corners. The inner emblem and boot splash stay byte-for-byte unchanged. Raw sources are not included in the public repository; without them the script stops, while `--test-root` in a temporary folder creates only synthetic stubs for tool checks.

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
