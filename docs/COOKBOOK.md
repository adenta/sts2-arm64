# Cookbook: Slay the Spire 2 native on the Steam Frame

Step by step, from a stock Steam Frame. Commands marked **PC** run on your computer; the rest run
on the Frame over ssh.

## 1. Developer Mode and ssh

On the Frame: **Steam Settings → System → Developer Mode**, switch it on. It asks you to set a
password. That password is for the `steamos` user, and Developer Mode also turns on the ssh server
(it stays on across reboots).

Find the Frame's IP address (Settings → Internet, or your router), then from your PC:

```bash
ssh steamos@<frame-ip>        # PC
```

Optional, so you don't type the password every time: `ssh-copy-id steamos@<frame-ip>` (PC).

## 2. Install the games

In Steam on the Frame, install:

- **Slay the Spire 2**
- **Half-Life: Alyx**: only for its arm64 `libsteam_api.so` (the Steamworks library for arm64).
  Any other native arm64 Steam app that ships one works too, such as Arcturus Vision Camera;
  `build.sh` searches your Steam libraries for one. No such app? Put an arm64 `libsteam_api.so`
  in `~/sts2-steamframe/` after cloning (step 4); `build.sh` uses that one first.

**Back up your saves first** (on the Frame):

```bash
cp -a ~/.local/share/SlayTheSpire2 ~/SlayTheSpire2-backup-$(date +%F)
```

**Branch:** if you play the beta, select it on the Frame too
(Properties → Game Versions & Betas → `public-beta`) and let it finish downloading *before* the
first launch. The default build rewrites a beta save without the beta-only content.

![Game Versions & Betas](img/betas.jpg)

## 3. The FMOD SDK

The game's audio engine. It can't be redistributed, but it's a free download:

1. **PC:** make a free account at https://www.fmod.com, go to **Download → FMOD Engine**, pick
   version **2.03.06**, **Linux**. You get `fmodstudioapi20306linux.tar.gz`.
   It has to be this version: the game ships FMOD 2.03.06 and its sound banks match it.

   ![FMOD download page](img/fmod-download.png)

2. Copy it to the Frame's home folder (`build.sh` looks there):

```bash
scp fmodstudioapi20306linux.tar.gz steamos@<frame-ip>:     # PC
```

## 4. Get this repo and build

```bash
git clone https://github.com/engival/sts2-steamframe ~/sts2-steamframe
cd ~/sts2-steamframe
./build.sh
```

`build.sh` downloads, patches and builds everything with the Frame's own compilers, then installs
the result into `~/sts2-steamframe/game/`. Takes about 25 minutes (the Godot engine is most of
it) and uses all CPU cores, so let the Frame sit. It is re-runnable: if something fails, fix it
and run it again; finished steps are skipped. Logs are in `~/sts2-steamframe/build/*.log`.

What it does, in order:

| Step | What | Source |
|---|---|---|
| 1 | SCons (build tool) in a Python venv | pip |
| 2 | Godot 4.5.1 export template with .NET, plus our patch | godotengine/godot release tarball |
| 3 | .NET 9.0.7 runtime for arm64 | Microsoft |
| 4 | fmod-gdextension 6.1.0-4.5.0 (game's FMOD plugin) against your FMOD SDK | utopia-rise/fmod-gdextension |
| 5 | spine-godot (game's Spine animation plugin), runtimes 4.2 | EsotericSoftware/spine-runtimes |
| 6 | Steamworks shim around Alyx's `libsteam_api.so` | this repo |
| 7 | Install into `game/` | |

Downloads are pinned and checksummed. Nothing outside `~/sts2-steamframe` is touched.

## 5. Steam settings

In Steam on the Frame: **Slay the Spire 2 → ⚙ → Properties**.

**Compatibility**: turn on **Show all compatibility tools**, then pick
**Steam Linux Runtime 4.0 for arm64**. Steam warns that it's "incompatible with this
application"; ignore that, it's exactly what we want: it stops Steam from running the game
through FEX.

![Compatibility](img/compatibility.jpg)

**General → Launch Options**:

```
/home/steamos/sts2-steamframe/game/run.sh %command%
```

![Launch options](img/launch-options.jpg)

`%command%` is Steam's own launch chain for the x86 game. `run.sh` keeps that chain (so Steam
tracks the game, overlay and playtime work) and swaps only the last part, the x86 game binary,
for our arm64 engine running the game's own `SlayTheSpire2.pck`.

## 6. Play

Launch it from the library as usual. The first launch takes a little longer (shader compilation)
and new effects hitch once the first time you see them.

If it doesn't start: `~/sts2-steamframe/game/last.log` has the whole launch.

### Optional tweaks

- **Lighter renderer**: `echo "--rendering-method mobile" > ~/sts2-steamframe/game/flags`.
  Godot's mobile renderer; in our tests it was about the same as the default (Forward+). Each
  renderer has its own shader cache, so switching restarts the one-time hitches.
- **Battery**: the game's Graphics settings: FPS Limit 30 saves ~1.5–2 W vs 60.

## Updating

```bash
cd ~/sts2-steamframe && git pull && ./build.sh
```

Game updates from Steam need nothing: `run.sh` picks up the new files at every launch.

## Uninstalling

Clear the Launch Options and set Compatibility back to default, then
`rm -rf ~/sts2-steamframe`. Your saves are in `~/.local/share/SlayTheSpire2/` and Steam Cloud,
untouched by any of this.

## Troubleshooting

| Symptom | Look at |
|---|---|
| Launch stuck at "Steam Cloud" | Another app's cloud sync is running (Steam does one at a time). Wait, or pause the other download. |
| "Steam Error" popup in game | `last.log`, lines starting `steam shim:`. A game update may have moved to a newer Steamworks SDK. |
| `GDExtension dynamic library not found` for **sentry** | Expected. Crash reporting has no arm64 build and is switched off. |
| `ld.so: object ... gameoverlayrenderer.so ... cannot be preloaded` | Expected. That's the x86 Steam overlay, injected by Steam; harmless. |
| Black screen / instant exit | `last.log`; check that `build.sh` ended with "done". |
