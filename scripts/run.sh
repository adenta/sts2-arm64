#!/bin/bash
# Slay the Spire 2 on a native arm64 Godot, for the Steam Frame.
#
# Steam: compatibility tool "Steam Linux Runtime 4.0 for arm64", launch options:
#     /home/steamos/sts2-steamframe/game/run.sh %command%
# Steam passes its whole launch chain (launch wrapper, reaper, runtime entry point,
# x86 game binary). We keep the chain and swap only the last argument, the x86
# binary, for our engine + the game's own .pck.
# Extra engine flags: one line in game/flags (e.g. --rendering-method mobile).

set -eu
umask 077
HERE=$(dirname "$(readlink -f "$0")")
exec > "$HERE/last.log" 2>&1
echo "run.sh $(date -Is)"

[ $# -ge 1 ] || { echo "usage: run.sh [launch chain...] GAME_BINARY"; exit 2; }
for arg in "$@"; do
    case "${arg##*/}" in
        fex-compat-tool|FEX|FEXInterpreter|box64|qemu-x86_64*)
            echo 'Select Steam Linux Runtime 4.0 for arm64 in Compatibility first.'; exit 2 ;;
    esac
done
GAME=${!#}
GAMEDIR=$(dirname "$GAME")
[ -f "$GAMEDIR/SlayTheSpire2.pck" ] || { echo "no SlayTheSpire2.pck in $GAMEDIR"; exit 1; }

# .NET data dir: the game's managed assemblies + our arm64 runtime over them.
# Private copies, not symlinks: hostfxr resolves symlinks and would take the x86 dir as the app dir.
# Prefer copy-on-write; never write through a link into the Steam depot.
SRC="$GAMEDIR/data_sts2_linuxbsd_x86_64"
DATA="$HERE/data_sts2_linuxbsd_arm64"
OVERLAY="$HERE/overlay"
[[ -f $SRC/sts2.dll && -x $HERE/godot.arm64 && -f $OVERLAY/libcoreclr.so ]] || {
    echo 'Incomplete game or runtime; complete ./build.sh first.'; exit 1;
}
mkdir -p "$DATA"
for f in "$SRC"/* "$OVERLAY"/*; do
	name=$(basename "$f")
	[ -e "$OVERLAY/$name" ] && f="$OVERLAY/$name"
	[ "$name" = sts2.dll ] && continue
	cp --reflink=auto --remove-destination "$f" "$DATA/$name"
done

# sts2.dll is IL-only but its PE header says x64 (0x8664); the arm64 runtime refuses it
# ("Failed to get GodotPlugins initialization function pointer"). Patched copy, machine -> ARM64.
# Redone whenever the source file changes (by content; Steam may keep depot mtimes).
STAMP=$(sha256sum < "$SRC/sts2.dll")
if [ ! -f "$DATA/sts2.dll" ] || [ "$STAMP" != "$(cat "$DATA/sts2.dll.src" 2>/dev/null)" ]; then
	cp --remove-destination "$SRC/sts2.dll" "$DATA/sts2.dll.tmp"
	pe=$(od -An -tu4 -j60 -N4 "$DATA/sts2.dll.tmp" | tr -d ' ')
	[[ $(od -An -tx1 -j"$((pe + 4))" -N2 "$DATA/sts2.dll.tmp" | tr -d ' ') == 6486 ]] || {
        echo 'Unexpected sts2.dll machine; check the installed depot.'; exit 1;
    }
    printf '\x64\xaa' | dd of="$DATA/sts2.dll.tmp" bs=1 seek=$((pe + 4)) conv=notrunc status=none
	mv -f "$DATA/sts2.dll.tmp" "$DATA/sts2.dll"
	echo "$STAMP" > "$DATA/sts2.dll.src"
	echo "patched sts2.dll machine -> arm64"
fi

export LD_LIBRARY_PATH="$HERE${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
EXTRA=()
[ -f "$HERE/flags" ] && read -r -a EXTRA < "$HERE/flags"

# Godot reads override.cfg from the main pack's directory, so the pack is run through a
# symlink here, beside our override.cfg (Sentry off). The game install stays untouched.
ln -sfn "$GAMEDIR/SlayTheSpire2.pck" "$HERE/SlayTheSpire2.pck"
[ -f "$HERE/override.cfg" ] || echo "WARNING: no override.cfg, Sentry crash reporting stays on"

set -- "${@:1:$#-1}" "$HERE/godot.arm64" --main-pack "$HERE/SlayTheSpire2.pck" "${EXTRA[@]}"
echo "Launching native Godot"
exec "$@"
