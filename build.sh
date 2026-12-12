#!/bin/bash
# sts2-steamframe: build everything on the Steam Frame and install it into game/.
#
#   cd ~/sts2-steamframe && ./build.sh
#
# Needs: the FMOD Engine SDK for Linux (fmodstudioapi20306linux.tar.gz) in this directory,
# and an arm64 libsteam_api.so: from an installed native arm64 Steam app (Half-Life: Alyx has one),
# or put in this directory by hand.
# Re-runnable: finished steps are skipped. Full build ~25 min on the Frame, mostly Godot.
# Logs: build/*.log
set -eu

ROOT=$(dirname "$(readlink -f "$0")")
B=$ROOT/build
OUT=$ROOT/game
JOBS=${JOBS:-2}
STEAM=$HOME/.local/share/Steam

GODOT_VER=4.5.1-stable
GODOT_SHA=559e11bdd85033640d49db67baa6f15be1128b2af38a5acc06e02b53363d8dde
DOTNET_VER=9.0.7
DOTNET_SHA=4708c57d7f8a0594a9d970528505c543ab05d8a75659604e1085133580a4d35e
FMOD_TGZ=fmodstudioapi20306linux.tar.gz
FMOD_SHA=592ad4d0dfef7d95294095ca9c3f4fc8739f2681d0c165db2c199daadf5ca09a
FMODGDE_TAG=6.1.0-4.5.0
SPINE_SHA=5cb78e77d3711ddcd80c7bd043bb11cf70fcc88c		# spine-runtimes branch 4.2
GODOTCPP_SHA=27d9dd23c83871e0619fca5dc2cddfbfd69e926a	# godot-cpp branch 4.5
STEAMAPI_SHA=6010ff5049f0154a270092cb93729f1fc691d28e3b8a6f5fc6f8fcccfbd1e508

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

fetch()	# fetch URL FILE SHA256
{
	if [ ! -f "$2" ]; then
		curl -fsSL --retry 2 -o "$2.part" "$1" || die "download failed: $1"
		mv "$2.part" "$2"
	fi
	echo "$3  $2" | sha256sum -c --quiet || die "checksum mismatch: $2"
}

library_dirs()	# every Steam library folder
{
	grep -E '^\s*"path"' "$STEAM/steamapps/libraryfolders.vdf" 2>/dev/null | cut -d'"' -f4
}

find_steam_api()	# an arm64 libsteam_api.so: one put in $ROOT by hand, else from an installed app, Half-Life: Alyx first
{
	local lib f
	[ -f "$ROOT/libsteam_api.so" ] && { echo "$ROOT/libsteam_api.so"; return; }
	for lib in $(library_dirs); do
		f="$lib/steamapps/common/Half-Life Alyx/game/bin/linuxsteamrtarm64/libsteam_api.so"
		[ -f "$f" ] && { echo "$f"; return; }
	done
	for lib in $(library_dirs); do
		find "$lib/steamapps/common" -name libsteam_api.so 2>/dev/null | while read -r f; do
			file -b "$f" | grep -q aarch64 && { echo "$f"; break; }
		done
	done | head -1
}

# ---------------------------------------------------------------- checks
[ "$(uname -m)" = aarch64 ] || die "run this on Linux (aarch64), not $(uname -m)"
for t in gcc g++ git curl patch file; do
	command -v $t > /dev/null || die "missing tool: $t"
done
MODE=${1:-all}
case $MODE in
    all|base|dotnet|spine|steamworks|godot|check) ;;
    *) echo 'usage: ./build.sh [check|dotnet|godot|spine|steamworks|base|all]' >&2; exit 2 ;;
esac
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || die 'JOBS must be positive'
missing=0
if [[ $MODE == all || $MODE == check ]]; then
    FMOD_ARCHIVE=${FMOD_ARCHIVE:-}
    for dir in "$ROOT" "$HOME/Downloads" "$HOME"; do
        if [[ -z $FMOD_ARCHIVE && -f $dir/$FMOD_TGZ ]]; then FMOD_ARCHIVE=$dir/$FMOD_TGZ; fi
    done
    if [[ ! -f $FMOD_ARCHIVE ]]; then
        echo "Missing $FMOD_TGZ in ~/Downloads" >&2; missing=1
    else
        FMOD_ARCHIVE=$(realpath "$FMOD_ARCHIVE")
        echo "$FMOD_SHA  $FMOD_ARCHIVE" | sha256sum -c --quiet || die 'FMOD SDK checksum mismatch'
    fi
fi
if [[ $MODE == all || $MODE == check || $MODE == steamworks ]]; then
    STEAM_API=${STEAM_API:-$(find_steam_api)}
    if [[ ! -f $STEAM_API ]] || ! file -Lb "$STEAM_API" | grep -q aarch64; then
        echo 'Missing ARM64 libsteam_api.so; set STEAM_API to its path' >&2; missing=1
    else
        STEAM_API=$(realpath "$STEAM_API")
        [[ $(sha256sum < "$STEAM_API" | cut -d' ' -f1) == "$STEAMAPI_SHA" ]] || die 'Steamworks differs from tested shim; review ABI before continuing'
    fi
    (( missing == 0 )) || exit 1
    if [[ $MODE == check ]]; then echo 'SDK inputs match'; exit 0; fi
fi
mkdir -p "$B" "$OUT/overlay"
cd "$B"
if [[ $MODE == dotnet || $MODE == base || $MODE == all ]]; then
# ---------------------------------------------------------------- .NET runtime
if [ ! -f "dotnet/host/fxr/$DOTNET_VER/libhostfxr.so" ]; then
	say ".NET $DOTNET_VER runtime (arm64)"
	fetch "https://builds.dotnet.microsoft.com/dotnet/Runtime/$DOTNET_VER/dotnet-runtime-$DOTNET_VER-linux-arm64.tar.gz" \
		"dotnet-runtime-$DOTNET_VER-linux-arm64.tar.gz" "$DOTNET_SHA"
	mkdir -p dotnet
	tar xzf "dotnet-runtime-$DOTNET_VER-linux-arm64.tar.gz" -C dotnet
fi
fi

if [[ $MODE == dotnet ]]; then exit 0; fi
# ---------------------------------------------------------------- scons
if [[ -x venv/bin/scons ]]; then
    :
elif command -v uv >/dev/null; then
    uv venv --allow-existing venv
    uv pip install --python venv/bin/python scons==4.11.1
else
	say "scons (python venv)"
	python3 -m venv venv
	venv/bin/pip -q install scons==4.11.1
fi
SCONS="nice -n 5 $B/venv/bin/scons"

if [[ $MODE == godot || $MODE == base || $MODE == all ]]; then
# ---------------------------------------------------------------- Godot engine
GODOT=$B/godot-$GODOT_VER
GODOT_BIN=$GODOT/bin/godot.linuxbsd.template_release.arm64.mono
if [ ! -f "$GODOT_BIN" ]; then
	say "Godot $GODOT_VER (export template, .NET) — the long one, ~15 min"
	fetch "https://github.com/godotengine/godot/releases/download/$GODOT_VER/godot-$GODOT_VER.tar.xz" \
		"godot-$GODOT_VER.tar.xz" "$GODOT_SHA"
	if [ ! -f "$GODOT/.patched" ]; then
		rm -rf "godot-$GODOT_VER"
		tar xf "godot-$GODOT_VER.tar.xz"
		for p in "$ROOT"/patches/godot/*.patch; do patch -d "$GODOT" -p1 < "$p"; done
		touch "$GODOT/.patched"
	fi
	(cd "$GODOT" && $SCONS platform=linuxbsd arch=arm64 target=template_release \
		module_mono_enabled=yes production=yes lto=none -j"$JOBS") > godot-build.log 2>&1 \
		|| die "Godot build failed, see $B/godot-build.log"
fi
fi

if [[ $MODE == spine || $MODE == base || $MODE == all ]]; then
# ---------------------------------------------------------------- Spine
SPINE_SO=spine-runtimes/spine-godot/example-v4-extension/bin/linux/libspine_godot.linux.template_release.arm64.so
if [ ! -f "$SPINE_SO" ]; then
	say "spine-godot (runtimes 4.2)"
	if [ ! -f spine-runtimes/.prepared ]; then
		rm -rf spine-runtimes
		git init -q spine-runtimes
		git -C spine-runtimes fetch -q --depth 1 https://github.com/EsotericSoftware/spine-runtimes "$SPINE_SHA"
		git -C spine-runtimes checkout -q FETCH_HEAD
		spine-runtimes/spine-godot/build/setup-extension.sh 4.5-stable false
		git -C spine-runtimes/spine-godot/godot-cpp fetch -q --depth 1 origin "$GODOTCPP_SHA"
		git -C spine-runtimes/spine-godot/godot-cpp checkout -q FETCH_HEAD
		touch spine-runtimes/.prepared
	fi
	(cd spine-runtimes/spine-godot && $SCONS platform=linux arch=arm64 target=template_release -j"$JOBS") \
		> spine-build.log 2>&1 || die "spine build failed, see $B/spine-build.log"
fi
fi

if [[ $MODE == steamworks || $MODE == all ]]; then
# Steamworks: the real arm64 lib renamed to libsteam_apX.so, behind our libsteam_api.so shim
"$B/venv/bin/python" -I - "$STEAM_API" "$OUT/overlay/libsteam_apX.so" <<'PY'
import sys
d = open(sys.argv[1], "rb").read()
old, new = b"\0libsteam_api.so\0", b"\0libsteam_apX.so\0"
assert d.count(old) == 1, "unexpected libsteam_api.so layout"
open(sys.argv[2], "wb").write(d.replace(old, new))
PY
gcc -shared -fPIC -O2 -o "$OUT/overlay/libsteam_api.so" "$ROOT/steam_shim/steam_shim.c" \
	-Wl,--no-as-needed -L"$OUT/overlay" -l:libsteam_apX.so -Wl,-rpath,'$ORIGIN'

fi
if [[ $MODE != all ]]; then exit 0; fi
# ---------------------------------------------------------------- FMOD
if [ ! -d fmodstudioapi20306linux ]; then
	say "FMOD SDK"
	tar xzf "$FMOD_ARCHIVE"
fi
mkdir -p fmodsdk
ln -sfn ../fmodstudioapi20306linux/api fmodsdk/linux

FMODGDE_SO=fmod-gdextension/demo/addons/fmod/libs/linux/libGodotFmod.linux.template_release.arm64.so
if [ ! -f "$FMODGDE_SO" ]; then
	say "fmod-gdextension $FMODGDE_TAG"
	if [ ! -f fmod-gdextension/.patched ]; then
		rm -rf fmod-gdextension
		git clone -q --depth 1 --branch "$FMODGDE_TAG" --recurse-submodules --shallow-submodules \
			https://github.com/utopia-rise/fmod-gdextension
		for p in "$ROOT"/patches/fmod-gdextension/*.patch; do patch -d fmod-gdextension -p1 < "$p"; done
		touch fmod-gdextension/.patched
	fi
	(cd fmod-gdextension && $SCONS platform=linux arch=arm64 target=template_release \
		fmod_lib_dir="$B/fmodsdk/" -j"$JOBS") > fmod-build.log 2>&1 \
		|| die "fmod-gdextension build failed, see $B/fmod-build.log"
fi

# ---------------------------------------------------------------- install into game/
say "install into $OUT"
install -m 755 "$GODOT_BIN" "$OUT/godot.arm64"
install -m 755 "$ROOT/scripts/run.sh" "$OUT/run.sh"
install -m 644 "$ROOT/scripts/override.cfg" "$OUT/override.cfg"

# .NET runtime, laid over the game's x86_64 self-contained publish by run.sh
cp -L -r "dotnet/shared/Microsoft.NETCore.App/$DOTNET_VER/." "$OUT/overlay/"
cp -L "dotnet/host/fxr/$DOTNET_VER/libhostfxr.so" "$OUT/overlay/"

# GDExtensions. FMOD keeps the x86_64 file name: the game's fmod.gdextension only lists that.
cp -L "$SPINE_SO" "$OUT/"
cp -L "$FMODGDE_SO" "$OUT/libGodotFmod.linux.template_release.x86_64.so"
cp -L fmodstudioapi20306linux/api/core/lib/arm64/libfmod.so.14 \
	fmodstudioapi20306linux/api/studio/lib/arm64/libfmodstudio.so.14 "$OUT/"

say "done"
cat <<EOF

In Steam (Slay the Spire 2 → Properties):
  Compatibility:  force "Steam Linux Runtime 4.0 for arm64" (turn on "Show all compatibility tools")
  Launch options: $OUT/run.sh %command%
Log of the last launch: $OUT/last.log
EOF
