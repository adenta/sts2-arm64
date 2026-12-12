#!/bin/bash
# Synthetic fixtures only. No Steam, game files, or network required.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp "$(dirname "$0")/run.sh" "$work/"
game="$work/test game"
src="$game/data_sts2_linuxbsd_x86_64"
data="$work/data_sts2_linuxbsd_arm64"
mkdir -p "$src" "$work/overlay"
touch "$work/overlay/libcoreclr.so" "$game/SlayTheSpire2.pck"
printf 'game' > "$src/other.dll"
truncate -s 60 "$src/sts2.dll"
printf '\x40\0\0\0PE\0\0\x64\x86' >> "$src/sts2.dll"
cat > "$work/godot.arm64" <<'SH'
#!/bin/bash
[[ $1 == --main-pack && -f $2 ]]
SH
chmod +x "$work/godot.arm64"
launch() { "$work/run.sh" "$@" "$game/SlayTheSpire2"; }
if launch /example/fex-compat-tool; then exit 1; else [[ $? == 2 ]]; fi
grep -q 'Steam Linux Runtime 4.0' "$work/last.log"
launch /usr/bin/env
[[ $(od -An -tx1 -j68 "$data/sts2.dll" | tr -d ' ') == 64aa ]]
[[ $(od -An -tx1 -j68 "$src/sts2.dll" | tr -d ' ') == 6486 ]]
[[ ! $src/other.dll -ef $data/other.dll ]]
printf 'update' >> "$src/sts2.dll"
launch
grep -aq update "$data/sts2.dll"
echo 'launcher fixtures passed'
