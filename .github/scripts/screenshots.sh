#!/bin/bash
# Opens the debug app in its designed states (App/LaunchScenario.swift) and takes a picture of each.
# Usage: screenshots.sh <simulator udid> <path to Retrosnap.app>
set -euo pipefail
udid=$1
app=$2
mkdir -p screenshots
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"

shoot() {
  local name=$1
  shift
  xcrun simctl launch --terminate-running-process "$udid" com.retrosnap.vintagecamera "$@" > /dev/null
  sleep 4
  xcrun simctl io "$udid" screenshot --type=jpeg "screenshots/$name.jpg" > /dev/null
}

shoot welcome -rsScreen welcome
shoot camera -rsScreen camera
shoot gallery -rsScreen gallery
