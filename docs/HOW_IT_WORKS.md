# How it works

Slay the Spire 2 ships as a Godot 4.5.1 game with C# scripting, published self-contained for
linux-x86_64:

| Piece | Arch | What we do |
|---|---|---|
| `SlayTheSpire2.pck` (scenes, scripts, art, audio) | neutral | used as-is from the Steam install |
| `sts2.dll` + other managed assemblies (game code, IL) | neutral | used as-is (one header byte, see below) |
| `SlayTheSpire2` (engine, Mega Crit's Godot fork "MegaDot 4.5.1") | x86_64 | stock Godot 4.5.1 built for arm64 |
| .NET 9 runtime (`libcoreclr.so`, …) | x86_64 | Microsoft's arm64 .NET 9.0.7 runtime |
| FMOD plugin + FMOD libs | x86_64 | fmod-gdextension built for arm64 + FMOD's arm64 libs |
| Spine plugin | x86_64 | spine-godot built for arm64 |
| Sentry plugin (crash reporting) | x86_64 | not built; switched off |
| `libsteam_api.so` (Steamworks) | x86_64 | Valve's arm64 build (from Alyx) behind a shim |

The engine fork doesn't matter in practice: the game's `GodotSharp.dll` (the C# binding layer) is
byte-identical to stock Godot 4.5.1's, so a stock engine speaks the same API.

## Launch (`scripts/run.sh`)

Steam is set to use *Steam Linux Runtime 4.0 for arm64* as the compatibility tool. For arm64
tools Steam doesn't insert FEX. The launch options put `run.sh` in front of Steam's chain
(launch wrapper → reaper → runtime entry point → game binary). `run.sh` replaces only the last
argument with `godot.arm64 --main-pack …/SlayTheSpire2.pck`, so everything Steam wraps around a
game still applies.

At each launch `run.sh`:

1. Builds `game/data_sts2_linuxbsd_arm64/`: the folder Godot's .NET support looks for next to the
   executable. It holds the game's managed assemblies plus our arm64 runtime on top. These are
   **hard links**, not symlinks: hostfxr resolves symlinks and would take the x86 folder as the
   app folder, then load the x86 `libcoreclr.so`.
2. Keeps a patched copy of `sts2.dll`. It is pure IL but its PE header says "x64" (machine
   0x8664); the arm64 runtime refuses to load an assembly marked for another CPU. The copy has
   the machine field set to ARM64 (0xAA64); nothing else changes. Redone when the game updates.
3. Runs the pack through a symlink in `game/`, so Godot reads our `override.cfg` beside it.

## Engine patch (`patches/godot/`)

GDExtension plugins are found through `.gdextension` files in the pack, which list one library per
platform/arch. The game's FMOD and Sentry entries only list `linux.x86_64`, so stock Godot finds no
arm64 entry and gives up. The patch falls back to the x86_64 entry's *file name*; exported games
load plugin libraries from beside the executable, where we put an arm64 build under that name
(`libGodotFmod.linux.template_release.x86_64.so` is an arm64 file). Spine has a real arm64 entry.

## fmod-gdextension patches

- `-m64 -fuse-ld=gold` were applied for every Linux build; gcc on arm64 rejects `-m64`.
- `common.h` uses `snprintf`/`sscanf` without `<cstdio>`; gcc 15 no longer includes it implicitly.

## Steamworks shim (`steam_shim/`)

Steam's arm64 client (`steamclient.so`) is part of the Frame's Steam, but games link to
`libsteam_api.so`, which is shipped per game. The x86 one can't load in an arm64 process; Valve's
arm64 build comes with arm64 Steam apps (Half-Life: Alyx, …) and is newer than the game's SDK. The
game uses Steamworks.NET, which calls the "flat" C API by name. Three mismatches:

1. **Missing functions.** The newer library dropped 63 flat functions the game's Steamworks.NET
   imports (e.g. `GetISteamGameSearch`). .NET binds lazily, but its init calls some. The shim
   provides them as stubs; the two dropped interface getters return a dummy object.
2. **SteamClient version check.** `SteamAPI_Init` validates the requested interface versions with
   the client; the arm64 client answers "unknown" for every `SteamClient0xx`, so init fails with
   "No SteamClient021". The shim removes `SteamClient*` from the list it passes on.
3. **Interface versions.** The game asks for older versions (`SteamClient021`, `SteamUtils010`, …)
   than the library was compiled for. The library's flat functions assume *its own* versions'
   method tables, so the old objects give wrong results (e.g. `GetISteamHTTP` → NULL). The shim
   maps every requested version to the library's (`SteamClient021` → `023`, …).

The real library is renamed `libsteam_apX.so` (same length, so its soname can be patched in place)
and is a dependency of the shim, so every function the shim doesn't define resolves to it.

Risk: a flat function whose arguments changed between the two SDKs would get wrong arguments.
None seen so far (Steam init and cloud saves work; achievements not yet confirmed). The shim logs its mappings to
`last.log` (`steam shim: …`).

## Sentry (`scripts/override.cfg`)

The game reports crashes and errors to Mega Crit through Sentry, in two halves: a native plugin
(no arm64 build, so it never loads) and Sentry.NET in C#. Without the native half the C# half used
to throw during init, which happened to stop it, but that depends on the order of calls inside
the game. Instead, `override.cfg` blanks the project setting `sentry/config/dsn` (the reporting
address). The game then logs `[Sentry.NET] Disabled: no DSN configured in project settings` and
never starts Sentry.

The game's separate gameplay statistics (`sts2-metric-upload.megacrit.com`) are controlled by its
own "Upload Gameplay Data" setting and are left to the player.

## Measurements (Steam Frame, 2026-12)

Whole-headset power, 30 s battery averages:

| Mode | Power |
|---|---|
| Streaming from a PC | 10.1 W |
| Native, 1080p, 60 fps | 14.7–15.5 W |
| Native, 1080p, 30 fps | 13.0 W |

The GPU sits at its top clock (903 MHz) in every native case: the game takes ~8–10 ms of GPU per
frame (the game's own shader effects; resolution and MSAA barely change it), and SteamVR's
compositor another ~25% for the virtual screen. The mobile renderer measured about the same as
Forward+. CPU is light: the game uses 20–35% of one core.

## Tools

`tools/pck.py`: list / cat / extract files from a Godot 4 `.pck`
(`python3 tools/pck.py list SlayTheSpire2.pck`).
