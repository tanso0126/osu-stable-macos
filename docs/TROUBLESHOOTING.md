# Troubleshooting

**English** · [한국어](TROUBLESHOOTING_KO.md) · [中文](TROUBLESHOOTING_ZH.md) · [日本語](TROUBLESHOOTING_JA.md)

Every item here is something that actually happened while getting osu!stable
running on an Apple Silicon Mac with CrossOver 25.0.1. Each one lists the
symptom, the cause, and the fix, so you can recognise it quickly.

---

## CrossOver hangs while creating a bottle

**Symptom.** CrossOver stops responding while installing, and has to be force
quit. The crash report points at `installationCompleted -> revealNewBottle`.
The main thread is waiting on Python's GIL while a worker thread waits on the
main thread — a deadlock. No bottle is produced.

**Cause.** A bug in the CrossOver 25.x installer UI. Stale `winedevice.exe`
processes left over from an earlier session make it much more likely.

**Fix.** Don't use the GUI. `install.sh` calls `cxbottle` directly:

```sh
"$CX/bin/cxbottle" --bottle osu --create --template win10_64
```

Clear any leftovers first:

```sh
pkill -9 -f winedevice.exe; pkill -9 -f wineserver
```

Once the bottle exists, keep using the generated `.app` — it talks to
`wineloader` and never enters the GUI code path.

---

## `winewrapper.exe:error: cannot execute ...`

**Symptom.** winetricks (or any script driving Wine) fails immediately with a
mangled command line.

**Cause.** `$CX/bin/wine` is a **Perl wrapper**, not the Wine binary. It expects
`CX_BOTTLE` in the environment and rewrites arguments on the way through, which
breaks quoted arguments like `/q /c:install.exe /q`.

**Fix.** Use `$CX/bin/wineloader`, the real Mach-O binary, with the environment
set explicitly:

```sh
CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" \
    "$CX/bin/wineloader" 'C:\osu!\osu!.exe'
```

`lib/dotnet.sh` builds a small shim directory that does exactly this, then puts
it first on `PATH` so winetricks picks it up.

---

## osu! exits instantly with a Mono assertion

**Symptom.**

```
* Assertion at mono/utils/mono-error.c:647,
  condition `error_code != MONO_ERROR_CLEANUP_CALLED_SENTINEL' not met
```

**Cause.** CrossOver ships `wine-mono`. osu!stable does not run on it.

**Fix.** Install the real .NET Framework 4.8. `winetricks dotnet48` pulls in
.NET 4.0 first, removes wine-mono, and sets `"*mscoree"="native"`. Keep that
override — removing it brings the crash back.

---

## Korean/Japanese/Chinese text renders as tofu boxes

**Symptom.** Every CJK glyph is an empty rectangle. Latin text is fine.

**Cause.** `winetricks gdiplus_winxp` sets `"*gdiplus"="native"` and drops the
Windows XP GDI+ into `drive_c/windows/syswow64/gdiplus.dll`. Native GDI+ does its
own font resolution and cannot reach CrossOver's macOS font bridge. osu!stable is
32-bit, so it loads syswow64 and hits this.

This matters because **[osu-winello][winello]**, the popular Linux installer,
runs:

```
winetricks -q ... dotnet48 dotnet20 gdiplus_winxp meiryo dxvk win10
```

That recipe is tuned for Linux and Japanese users. On macOS only `dotnet48` is
needed; `gdiplus_winxp` is actively harmful and `meiryo` has no Hangul at all.

**Fix.** Delete `"*gdiplus"="native"` from `user.reg` and restore the built-in:

```sh
cp "$CX/lib/wine/i386-windows/gdiplus.dll" \
   "$BOTTLE/drive_c/windows/syswow64/gdiplus.dll"
```

`install.sh` detects this and offers to undo it.

[winello]: https://github.com/NelloKudo/osu-winello

---

## The Korean font changes every time the game starts

**Symptom.** Hangul renders in some random display font — a handwriting or
novelty face — and it is a *different* one after a restart.

**Cause.** Three things together:

1. A fresh bottle has an **empty** `drive_c/windows/Fonts`. Every glyph is
   borrowed from macOS through Wine's font bridge.
2. Wine registers **every** font in `~/Library/Fonts`. With a few hundred display
   fonts installed, a CJK request can land on anything, and the winner depends on
   font-cache ordering — hence the drift between launches.
3. Wine's fallback chain asks for specific Windows families:

   ```
   "Tahoma" = GULIM.TTC,Gulim -> MSGOTHIC.TTC,MS UI Gothic
              -> MINGLIU.TTC,PMingLiU -> SIMSUN.TTC,SimSun
              -> MALGUN.TTF,Malgun Gothic -> ...
   ```

   **Gulim is first** for Korean, so installing only Malgun Gothic does nothing.
   CrossOver also ships `[Software\Wine\Fonts\Replacements] "Gulim"="NanumGothic"`,
   which bounces the request straight back into the host font pile.

**Fix.** Wine matches on the family name *inside* the file, not the filename —
copying `NotoSansKR-Regular.otf` to `malgun.ttf` achieves nothing. `install.sh`
rewrites the font's `name` table (IDs 1/2/4/6, dropping 16/17) so the file really
is called `Gulim`, installs it into the bottle, registers it under **both**
`Windows\CurrentVersion\Fonts` and `Windows NT\CurrentVersion\Fonts`, and deletes
the Replacements entries.

Nothing else on the system is called `Gulim`, so there is no competition and the
result is stable. Clearing the font cache turned out to be unnecessary.
