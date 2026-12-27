#!/bin/bash
# Opens the debug app in its designed states (App/LaunchScenario.swift) and takes a picture of each.
# Usage: docs/screenshots.sh <simulator udid> <path to Retrosnap.app>
set -euo pipefail
udid=$1
app=$2
mkdir -p docs/screenshots
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"

shoot() {
  local name=$1
  shift
  xcrun simctl launch --terminate-running-process "$udid" com.retrosnap.vintagecamera "$@" > /dev/null
  sleep 4
  xcrun simctl io "$udid" screenshot --type=jpeg "docs/screenshots/$name.jpg" > /dev/null
}

shoot 01-welcome -rsScreen welcome
shoot 02-how -rsScreen how
shoot 03-camera -rsScreen camera -rsPrints 14
shoot 04-films -rsScreen camera -rsSheet 1 -rsPrints 4
shoot 05-blank -rsScreen darkroom
shoot 06-developing -rsScreen darkroom -rsDevelop 0.42
shoot 07-print -rsScreen darkroom -rsDevelop 0.74 -rsLifted 1 -rsLeak 1
shoot 08-done -rsScreen darkroom -rsVariant empty -rsPrints 5
shoot 09-gallery -rsScreen gallery
shoot 10-settings -rsScreen settings
shoot 11-nocturne -rsScreen look -rsCamera noct
shoot 12-tintype -rsScreen look -rsCamera tint
shoot 13-blueprint -rsScreen look -rsCamera blue
shoot 14-night-bus -rsScreen look -rsCamera bus
shoot 15-attic -rsScreen look -rsCamera attic
shoot 16-ember -rsScreen look -rsCamera ember
sips --resampleWidth 590 docs/screenshots/*.jpg > /dev/null
