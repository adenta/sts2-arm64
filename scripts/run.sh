#!/bin/bash
# Slay the Spire 2 on a native arm64 Godot, for the Steam Frame.
#
# Steam: compatibility tool "Steam Linux Runtime 4.0 for arm64", launch options:
#     /home/steamos/sts2-steamframe/game/run.sh %command%
# Steam passes its whole launch chain (launch wrapper, reaper, runtime entry point,
# x86 game binary). We keep the chain and swap only the last argument, the x86
# binary, for our engine + the game's own .pck.
# Extra engine flags: one line in game/flags (e.g. --rendering-method mobile).

HERE=$(dirname "$(readlink -f "$0")")
exec > "$HERE/last.log" 2>&1
echo "run.sh $(date '+%F %T'): $*"

[ $# -ge 1 ] || { echo "usage: run.sh [launch chain...] GAME_BINARY"; exit 2; }
GAME=${!#}
GAMEDIR=$(dirname "$GAME")
[ -f "$GAMEDIR/SlayTheSpire2.pck" ] || { echo "no SlayTheSpire2.pck in $GAMEDIR"; exit 1; }

# .NET data dir: the game's managed assemblies + our arm64 runtime over them.
# Hard links, not symlinks: hostfxr resolves symlinks and would take the x86 dir as the app dir.
# Re-linked every launch, so game updates (new inodes) are picked up.
SRC="$GAMEDIR/data_sts2_linuxbsd_x86_64"
DATA="$HERE/data_sts2_linuxbsd_arm64"
OVERLAY="$HERE/overlay"
mkdir -p "$DATA"
for f in "$SRC"/* "$OVERLAY"/*; do
	name=$(basename "$f")
	[ -e "$OVERLAY/$name" ] && f="$OVERLAY/$name"
	[ "$name" = sts2.dll ] && continue
	[ "$f" -ef "$DATA/$name" ] || ln -f "$f" "$DATA/$name" || cp -f "$f" "$DATA/$name"
done

# sts2.dll is IL-only but its PE header says x64 (0x8664); the arm64 runtime refuses it
# ("Failed to get GodotPlugins initialization function pointer"). Patched copy, machine -> ARM64.
# Redone whenever the source file changes (inode/size/mtime; Steam may keep depot mtimes).
STAMP=$(stat -c '%i %s %Y' "$SRC/sts2.dll")
if [ ! -f "$DATA/sts2.dll" ] || [ "$STAMP" != "$(cat "$DATA/sts2.dll.src" 2>/dev/null)" ]; then
	cp -f "$SRC/sts2.dll" "$DATA/sts2.dll.tmp"
	pe=$(od -An -tu4 -j60 -N4 "$DATA/sts2.dll.tmp" | tr -d ' ')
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
echo "exec: $*"
exec "$@"
