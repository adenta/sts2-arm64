# Snapdragon / Omarchy ARM64 (experimental)

This branch adapts engival's Steam Frame launcher. It is not a verified port yet.
Use your own Linux Steam installation. No game files or proprietary binaries belong in Git.

## Build outside the Steam library

Use a checkout without spaces, GCC/G++, Git, curl, file, patch, uv and the usual
Godot Linux development headers. The default is two jobs; set `JOBS=1` if needed.
Plug in the laptop. No root privileges are needed.

```sh
git clone -b googlebook https://github.com/adenta/sts2-arm64 ~/.local/share/sts2-arm64
cd ~/.local/share/sts2-arm64
./build.sh base        # .NET, Godot and Spine, no proprietary SDKs
./scripts/test-launcher.sh
```

Individual targets: `dotnet`, `godot`, `spine`, `steamworks`. These cache outputs;
only `./build.sh all` assembles the complete launcher. Component logs go in `build/`.

* Obtain FMOD Engine 2.03.06 Linux from [FMOD](https://www.fmod.com/download).
  Leave `fmodstudioapi20306linux.tar.gz` in `~/Downloads` or set `FMOD_ARCHIVE`.
* Use a permitted Linux ARM64 `libsteam_api.so` via `STEAM_API` or the checkout root.
  See the upstream [cookbook](COOKBOOK.md). The adapter expects the exact tested binary,
  not `steamclient.so` or the Android library. The Linux ARM64 plugin in
  [Steamworks.NET](https://github.com/rlabrecque/Steamworks.NET/tree/ea51b029a5dbcb47a99d3c1fac930b811672ed32/com.rlabrecque.steamworks.net/Plugins/linuxarm64)
  matches that fingerprint. Respect Valve's terms. Do not redistribute it.

```sh
./build.sh check       # nonzero for missing or unexpected SDK inputs
./build.sh all
./scripts/diagnose.sh  # nonzero if required binaries aren't staged
```

## First run

Back up saves first. Use the same game branch, a disposable test profile and disable
Cloud sync for the first test. Record the original Steam launch options and compatibility
selection. Follow the [Steam settings](COOKBOOK.md) using the **absolute** launch path
printed by `build.sh`, not the Steam Frame home directory. Steam can register ARM64
runtime 4185400 before installing it. Wait for the runtime download to complete.

Check `game/last.log` for renderer and Steam initialization, then test combat and
save/quit/resume before considering sync. This branch rejects known emulator commands.
To roll back, restore the two Steam settings before removing the checkout. Keep backups.
