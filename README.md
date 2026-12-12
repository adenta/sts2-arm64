> **Experimental Googlebook branch:** see [Omarchy ARM64 instructions](docs/GOOGLEBOOK.md). The results below are upstream Steam Frame results, not XPS test results.

# sts2-steamframe

**Slay the Spire 2, running natively on the Steam Frame.** No FEX, no streaming.

**This isn't a VR port.** It's the regular flat-screen game, running in the Frame's theatre mode.

Slay the Spire 2 is a Godot 4.5.1 + C# (.NET 9) game. Its game code (`sts2.dll`) and data
(`SlayTheSpire2.pck`) don't depend on the CPU; only the engine, the .NET runtime and three native
plugins are x86_64. This project builds arm64 versions of those on the Frame itself and runs
**your own, unmodified Steam install** of the game with them.

Under FEX (Steam's default for x86 games on the Frame) the game crashes at launch. With this it
plays: menus, runs, shop, audio, Steam login and cloud saves.

- **Everything is built on the Frame**, with the tools SteamOS already ships. No PC toolchain,
  no cross-compiling, nothing installed with pacman.
- **No game files in this repo.** You need to own the game on Steam.
- **Unofficial.** Not affiliated with Mega Crit or Valve. Don't report bugs from this port to
  Mega Crit; report them here.

## What you need

- A Steam Frame with **Developer Mode** on (gives you `ssh`).
- Slay the Spire 2, installed on the Frame.
- An **arm64 `libsteam_api.so`** (the Steamworks library), which can't be redistributed. Either:
  - a native arm64 Steam app installed on the Frame that ships one, such as **Half-Life: Alyx**
    or **Arcturus Vision Camera** (`build.sh` finds it), or
  - an arm64 `libsteam_api.so` you put in `~/sts2-steamframe/` yourself.
- The **FMOD Engine SDK 2.03.06 for Linux** (free account at fmod.com; not redistributable).
- About 3 GB of free space and ~25 minutes of build time.

## Quick start

Full walkthrough with screenshots: **[docs/COOKBOOK.md](docs/COOKBOOK.md)**.

```bash
# on the Frame (ssh steamos@<frame-ip>)
git clone https://github.com/engival/sts2-steamframe ~/sts2-steamframe
# with fmodstudioapi20306linux.tar.gz copied into ~ (home), then:
cd ~/sts2-steamframe && ./build.sh
```

Then in Steam, Slay the Spire 2 → Properties:

| Setting | Value |
|---|---|
| Compatibility → tool | **Steam Linux Runtime 4.0 for arm64** (turn on "Show all compatibility tools") |
| General → Launch Options | `/home/steamos/sts2-steamframe/game/run.sh %command%` |

## Things to know

- **Use the same game branch as your save.** A save from the `public-beta` branch loaded by the
  default build loses the beta-only content (it rewrites `progress.save`). Back up
  `~/.local/share/SlayTheSpire2/` before you start.
- **First-time effects stutter briefly** while their shaders compile for the Frame's GPU. Each one
  only once; the cache persists. Quit through the menu so the cache gets saved.
- **Crash reporting (Sentry) is switched off**, so a modified engine doesn't send crash reports
  to Mega Crit. The game's own "Upload Gameplay Data" setting (run statistics, sent to Mega Crit's
  metrics server) is untouched: your choice, in the game's General settings.
- **Power**: about 13–15 W for the whole headset, vs ~10 W when streaming from a PC. Hardware
  video decoding is hard to beat; this is for playing without a PC.
- A game update that changes the Steamworks SDK version could break Steam login; see
  [docs/HOW_IT_WORKS.md](docs/HOW_IT_WORKS.md).

How it works, and what each piece is for: [docs/HOW_IT_WORKS.md](docs/HOW_IT_WORKS.md).

## License

This repository: MIT (see `LICENSE`). It downloads and builds Godot (MIT), the .NET runtime (MIT),
fmod-gdextension (MIT) and spine-runtimes (Spine Runtimes License). FMOD and the Steamworks library
are proprietary and come from your own downloads/installs. Slay the Spire 2 belongs to Mega Crit.
