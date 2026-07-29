# osu!stable on macOS

**English** · [한국어](README_KO.md) · [中文](README_ZH.md) · [日本語](README_JA.md)

Installs **osu!stable** on your Mac using CrossOver.

Korean, Japanese and Chinese song titles show up properly, and `.osz` beatmap
files open with a double-click.

Tested on macOS 26 (Apple Silicon) with CrossOver 25.0.1.

## What you need

- macOS 11 or newer
- **[CrossOver](https://www.codeweavers.com/crossover)** — a paid app with a
  14-day free trial

## Install

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

Takes 20–30 minutes, mostly downloading. Leave it running.

When it's done, open **osu!stable** from Launchpad or Spotlight.

## Options

Most people don't need any of these.

```
./install.sh --lang ja      # song title language: ko, ja, zh, or none
                            # (taken from your Mac's language by default)
./install.sh --no-fonts     # skip the font setup
./install.sh --no-app       # don't create the app icon
./install.sh -y             # don't ask anything, just install
```

Safe to run again if something fails — it picks up where it left off.

## Something not working?

See **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)**.

## Worth knowing

- Input lag is a little higher than osu!lazer, which runs natively on macOS.
  For serious play lazer is the better choice; stable is for skins that lazer
  can't fully use.
- Close osu! before editing its config file. The game overwrites it on exit.

## Licence

MIT. See [LICENSE](LICENSE).

osu! is © ppy Pty Ltd. CrossOver is © CodeWeavers. This project is not
affiliated with either.
