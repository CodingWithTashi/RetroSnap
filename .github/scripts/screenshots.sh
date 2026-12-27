#!/bin/bash
# Opens the debug app in its designed states (App/LaunchScenario.swift) and takes a picture of each.
# Usage: screenshots.sh <simulator udid> <path to Retrosnap.app>
set -euo pipefail
udid=$1
app=$2
mkdir -p docs/screenshots docs/store-raw
xcrun simctl bootstatus "$udid" -b
# The clock App Store screenshots show.
xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularMode active --cellularBars 4 || true
# The unit tests leave four frames of a print's film in the test host's temporary folder.
find "$HOME/Library/Developer/CoreSimulator/Devices/$udid/data" -path '*reel-frames*' -name 'reel-frame-*.jpg' \
  -exec cp {} docs/screenshots/ \; 2> /dev/null || true
cp docs/screenshots/reel-frame-*.jpg docs/store-raw/ 2> /dev/null || true
xcrun simctl install "$udid" "$app"
# The first launch after an install is slow, and its picture would be of an empty window.
xcrun simctl launch --terminate-running-process "$udid" com.retrosnap.vintagecamera -rsScreen camera > /dev/null
sleep 12

shoot() {
  local name=$1
  shift
  xcrun simctl launch --terminate-running-process "$udid" com.retrosnap.vintagecamera "$@" > /dev/null
  sleep 4
  xcrun simctl io "$udid" screenshot --type=jpeg "docs/screenshots/$name.jpg" > /dev/null
}

# TEMPORARY: the same at full size, to make the App Store screenshots from.
store() {
  local name=$1
  shift
  xcrun simctl launch --terminate-running-process "$udid" com.retrosnap.vintagecamera "$@" > /dev/null
  sleep 4
  xcrun simctl io "$udid" screenshot --type=jpeg "docs/store-raw/$name.jpg" > /dev/null
  sips -s format jpeg -s formatOptions 82 "docs/store-raw/$name.jpg" --out "docs/store-raw/$name.jpg" > /dev/null
}

store develop -rsScreen darkroom -rsDevelop 0.5 -rsPhoto s1 -rsNotes 6
store print -rsScreen darkroom -rsDevelop 0.74 -rsLifted 1 -rsLeak 1 -rsPhoto s1 -rsNotes 6
store burn -rsScreen darkroom -rsDevelop 0.74 -rsLifted 1 -rsBurn 1 -rsNotes 6 -rsPhoto s11 -rsCamera tint
store solarise-a -rsScreen darkroom -rsDevelop 0.62 -rsLifted 1 -rsSolarise 1 -rsNotes 9 -rsPhoto s3
store solarise-b -rsScreen darkroom -rsDevelop 0.62 -rsLifted 1 -rsSolarise 1 -rsNotes 9 -rsPhoto s6 -rsCamera noct
store solarise-c -rsScreen darkroom -rsDevelop 0.62 -rsLifted 1 -rsSolarise 1 -rsNotes 9 -rsPhoto s11 -rsCamera tint
store tone-sepia -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone sepia -rsNotes 12 -rsPhoto s6 -rsCamera noct
store tone-iron -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone iron -rsNotes 12 -rsPhoto s12 -rsCamera bus
store tone-copper -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone copper -rsNotes 12 -rsPhoto s5
store tone-selenium -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone selenium -rsNotes 12 -rsPhoto s9 -rsCamera attic
store tone-gold -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone gold -rsNotes 12 -rsPhoto s1
store notebook -rsScreen notebook -rsNotes 9
store films -rsScreen camera -rsSheet 1 -rsPrints 14
store camera -rsScreen camera -rsPrints 14
store gallery -rsScreen gallery
store welcome -rsScreen welcome -rsDevelop 0.7 -rsLifted 1
store viewer -rsScreen viewer
for film in film disp inst digi vhs noct tint blue bus attic ember; do
  store "look-$film" -rsScreen look -rsCamera "$film"
done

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
shoot 25-film -rsScreen look -rsCamera film
shoot 26-disposable -rsScreen look -rsCamera disp
shoot 27-instant -rsScreen look -rsCamera inst
shoot 28-digicam -rsScreen look -rsCamera digi
shoot 29-camcorder -rsScreen look -rsCamera vhs
shoot 11-nocturne -rsScreen look -rsCamera noct
shoot 12-tintype -rsScreen look -rsCamera tint
shoot 13-blueprint -rsScreen look -rsCamera blue
shoot 14-night-bus -rsScreen look -rsCamera bus
shoot 15-attic -rsScreen look -rsCamera attic
shoot 16-ember -rsScreen look -rsCamera ember
shoot 17-burned -rsScreen darkroom -rsDevelop 0.74 -rsLifted 1 -rsBurn 1 -rsNotes 4 -rsPhoto s1
shoot 18-solarised -rsScreen darkroom -rsDevelop 0.62 -rsLifted 1 -rsSolarise 1 -rsNotes 9 -rsPhoto s6 -rsCamera noct
shoot 19-sepia -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone sepia -rsNotes 12 -rsPhoto s1
shoot 20-iron -rsScreen darkroom -rsDevelop 0.72 -rsLifted 1 -rsTone iron -rsNotes 12 -rsPhoto s12 -rsCamera bus
shoot 21-notebook -rsScreen notebook -rsNotes 7
shoot 22-viewer -rsScreen viewer
shoot 23-welcome-print -rsScreen welcome -rsDevelop 0.7 -rsLifted 1
shoot 24-welcome-developing -rsScreen welcome -rsDevelop 0.45
sips --resampleWidth 590 docs/screenshots/*.jpg > /dev/null
