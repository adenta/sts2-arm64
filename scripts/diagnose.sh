#!/bin/bash
# Read-only checks; does not start Steam, stage game files, or print the environment.
set -eu
root=$(dirname "$(dirname "$(readlink -f "$0")")")
steam=${STEAM:-$HOME/.local/share/Steam}
game=${1:-$steam/steamapps/common/Slay the Spire 2}
status=0
printf 'Host: %s\n' "$(uname -m)"
if [[ -f $steam/steamapps/appmanifest_4185400.acf ]]; then
    echo 'Steam ARM64 runtime manifest present'
else
    echo 'No ARM64 runtime manifest in primary library; check Steam Compatibility'
fi
if [[ -f $game/SlayTheSpire2.pck && -f $game/data_sts2_linuxbsd_x86_64/sts2.dll ]]; then
    echo 'Linux game files present'
else
    echo 'Linux depot missing; pass game path for another library'; status=1
fi
"$root/build.sh" check || status=1
for f in godot.arm64 overlay/libcoreclr.so overlay/libsteam_api.so overlay/libsteam_apX.so \
    libGodotFmod.linux.template_release.x86_64.so libfmod.so.14 libfmodstudio.so.14 \
    libspine_godot.linux.template_release.arm64.so; do
    if file -Lb "$root/game/$f" | grep -q aarch64; then echo "ARM64: $f"
    else echo "Not staged or wrong architecture: $f"; status=1; fi
done
exit "$status"
