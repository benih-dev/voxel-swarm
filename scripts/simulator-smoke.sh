#!/usr/bin/env bash
# Installs the Debug simulator build on a small and a large iPhone, screenshots the
# lobby and shop, then plays two autopilot runs (level-ups, game over, back to the
# lobby, restart). Screenshots land in ./screenshots.
set -uo pipefail

APP=build/Build/Products/Debug-iphonesimulator/VoxelSwarm.app
BUNDLE=dev.benih.voxelswarm
mkdir -p screenshots
status=0

pick() {
  xcrun simctl list devices available -j | python3 -c '
import json, re, sys
pattern = sys.argv[1]
devices = json.load(sys.stdin)["devices"]
found = [d for runtime, ds in devices.items() if "iOS" in runtime for d in ds if re.search(pattern, d["name"])]
print(found[-1]["udid"] if found else "")' "$1"
}

running() { xcrun simctl spawn "$1" launchctl list | grep -c "$BUNDLE" > /dev/null; }

run_device() {
  local label=$1 udid=$2
  [ -n "$udid" ] || { echo "No simulator for $label"; return; }
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b > /dev/null
  xcrun simctl install "$udid" "$APP"

  xcrun simctl launch "$udid" "$BUNDLE"; sleep 8
  xcrun simctl io "$udid" screenshot "screenshots/$label-lobby.png"
  xcrun simctl terminate "$udid" "$BUNDLE"

  SIMCTL_CHILD_VOXEL_OPEN_SHOP=1 xcrun simctl launch "$udid" "$BUNDLE"; sleep 8
  xcrun simctl io "$udid" screenshot "screenshots/$label-shop.png"
  xcrun simctl terminate "$udid" "$BUNDLE"

  SIMCTL_CHILD_VOXEL_AUTOSTART=1 SIMCTL_CHILD_VOXEL_AUTOPILOT=1 xcrun simctl launch "$udid" "$BUNDLE"
  for t in $(seq 3 3 120); do
    sleep 3
    xcrun simctl io "$udid" screenshot "screenshots/$label-run-$(printf %03d "$t")s.png" > /dev/null 2>&1
    running "$udid" || { echo "$label: app stopped running at ${t}s"; status=1; break; }
  done
  xcrun simctl shutdown "$udid"
}

run_device small "$(pick '^iPhone SE')"
run_device large "$(pick 'Pro Max$')"
exit $status
