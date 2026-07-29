# osu!stable on macOS

Sets up **osu!stable** in a CrossOver bottle on macOS — including the parts that
are easy to get wrong: the .NET runtime, CJK font fallback, a proper `.app`
bundle, and `.osz` file association.

Tested on macOS 26 (Apple Silicon) with CrossOver 25.0.1.

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

Then launch **osu!stable** from Launchpad or Spotlight.

---

## Why bother?

osu!lazer runs natively on macOS, and for most people that is the right answer.
But lazer only reproduces *gameplay* skinning — song select, the results screen,
menu graphics and UI sounds are lazer's own and legacy skins cannot touch them.
If you want a skin exactly as its author drew it, you need stable, and stable is
Windows-only.

The usual options have aged badly:

| Project | Status |
| --- | --- |
| [ppy/osu-wine](https://github.com/ppy/osu-wine) | last commit **2018**, Wineskin + XQuartz, Intel only |
| [Whisky](https://github.com/Whisky-App/Whisky) | discontinued **April 2025** |
| [Techno-coder/osu-macOS-Agent](https://github.com/Techno-coder/osu-macOS-Agent) | last commit 2021, diagnostics only |
| [aidswidjaja/osu-mac](https://github.com/aidswidjaja/osu-mac) | Wineskin docs, 2023 |
| [osu-winello](https://github.com/NelloKudo/osu-winello) | actively maintained, but **Linux only** |

This repo covers the CrossOver path on current macOS, and documents the traps
that cost real time — see **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)**.

## Requirements

- macOS 11 or newer, Intel or Apple Silicon
- **[CrossOver](https://www.codeweavers.com/crossover)** — paid, 14-day trial.
  Version 24+ recommended on Apple Silicon.
- Python 3 (ships with macOS). `fontTools` and `Pillow` are installed on demand.

CrossOver is a commercial product. This project is not affiliated with
CodeWeavers or ppy.

## What the installer does

| Step | Notes |
| --- | --- |
| Create the bottle | via `cxbottle`, because the CrossOver 25.x GUI can deadlock in `revealNewBottle` |
| Install osu! | runs the official `osu!install.exe`, which downloads the game |
| Install .NET 4.8 | osu!stable crashes on the bundled wine-mono |
| Pin CJK fonts | rewrites font family names so Wine's fallback chain resolves them |
| Build the `.app` | AppleScript applet, icon extracted from `osu!.exe` |
| Register file types | `.osz` / `.osk` / `.osr` open with osu!stable |

Everything is idempotent — re-running skips work that is already done.

### Options

```
./install.sh --lang ko          # CJK font pack: ko | ja | zh | none (default: auto)
./install.sh --bottle myosu     # bottle name (default: osu)
./install.sh --installer ./osu!install.exe
./install.sh --no-app           # skip the .app bundle
./install.sh --no-fonts         # skip font setup
./install.sh -y                 # don't prompt
```

## Highlights

**Never touches the CrossOver GUI.** Bottle creation, installation and launching
all go through `cxbottle` and `wineloader` directly. The UI code path that
deadlocks is never entered.

**CJK text stays put.** A fresh bottle has an empty `windows/Fonts` and borrows
glyphs from macOS. Wine registers every font in `~/Library/Fonts`, so Korean can
land on a random display face — and pick a *different* one after a restart. The
installer writes real fonts into the bottle whose internal family names have been
rewritten to `Gulim` / `MS Gothic` / `SimSun`, the names Wine's fallback chain
actually asks for, and removes CrossOver's redirections.

**File association really works.** macOS delivers opened files to an app as an
Apple Event, not as `argv`, so a shell-script bundle silently ignores them. The
bundle here is an AppleScript applet with a real `on open` handler.

## Migrating from osu!lazer

lazer stores every file under its content hash, so copying `files/` on its own is
useless. The scripts in `tools/lazer-migrate/` read `client.realm` to recover the
filename↔hash mapping, rebuild real `Songs/` folders, and translate scores into
`scores.db`.

```sh
cd tools/lazer-migrate
npm install
node export-beatmaps.js --dry     # preview
node export-beatmaps.js
node export-scores.js
```

Quit both games first. Then press <kbd>F5</kbd> at song select to rescan.

Caveats:

- Scores map cleanly for **mania** (both games use a 1,000,000 scale and the
  judgements correspond 1:1). Other rulesets are approximate.
- Mods with no stable equivalent are dropped: `CL` `DC` `HO` `IN` `WU`.
- Replay files are copied, but lazer replays will not play back correctly in
  stable — they are there so the score list is populated.
- `scores.db` is backed up to `scores.db.bak` before writing.

## Known limitations

- Input latency is higher than native osu!lazer. If you play competitively,
  lazer is the better client; use stable for skins.
- Multiplayer works, but is untested here at any scale.
- CrossOver's own GUI may still misbehave on 25.x — that is upstream.

## Licence

MIT. See [LICENSE](LICENSE).

osu! is © ppy Pty Ltd. CrossOver is © CodeWeavers. Noto fonts are licensed under
the SIL Open Font License and are downloaded at install time, not redistributed
here.
