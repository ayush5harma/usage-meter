#!/usr/bin/env bash
# install.sh --uninstall against a throwaway HOME, with launchctl replaced by
# a stub on PATH, so nothing on the Mac that runs this changes.
# Usage: bash test/uninstall/run-all.sh
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LABEL="com.ayushsharma.usage-meter"
WORK="$(mktemp -d)"
trap 'chmod -R u+w "$WORK" 2>/dev/null; rm -rf "$WORK"' EXIT
PASS=0
FAIL=0

ok() { PASS=$((PASS + 1)); printf 'ok    %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

mkdir -p "$WORK/bin"
# shellcheck disable=SC2016  # $CALLS is for the stub to expand, not this script
printf '#!/bin/sh\necho "launchctl $*" >>"$CALLS"\n' >"$WORK/bin/launchctl"
chmod +x "$WORK/bin/launchctl"

# setup <case>: a fresh HOME and app folder, with the app and the collector in
# place. Leaves $HOME_DIR, $PLIST, $APP, $STATS, $CALLS and $OUT for the checks.
setup() {
  HOME_DIR="$WORK/$1/home"
  APP="$WORK/$1/apps/Usage Meter.app"
  PLIST="$HOME_DIR/Library/LaunchAgents/$LABEL.plist"
  STATS="$HOME_DIR/.local/bin/usage-meter-stats"
  CALLS="$WORK/$1/calls"
  OUT="$WORK/$1/out"
  mkdir -p "$HOME_DIR/Library/LaunchAgents" "$HOME_DIR/.local/bin" "$APP/Contents"
  echo collector >"$STATS"
  : >"$CALLS"
}
run_uninstall() {
  env -u AGENT_LABEL -u APP_NAME -u BIN_DIR -u USAGE_METER_CACHE_DIR \
    HOME="$HOME_DIR" APP_DIR="$(dirname "$APP")" CALLS="$CALLS" PATH="$WORK/bin:$PATH" \
    bash "$DIR/install.sh" --uninstall >"$OUT" 2>&1
  # shellcheck disable=SC2034  # read by the checks, through eval
  STATUS=$?
}
untouched() {
  check "$1: exits non-zero" '[ "$STATUS" -ne 0 ]'
  check "$1: says another tool manages it" 'grep -q "another tool manages" "$OUT"'
  check "$1: the plist stays" '[ -e "$PLIST" ] || [ -L "$PLIST" ]'
  check "$1: the app stays" '[ -d "$APP" ]'
  check "$1: the collector stays" '[ -f "$STATS" ]'
  check "$1: nothing is unloaded" '! grep -q "^launchctl" "$CALLS"'
}

setup own
echo own >"$PLIST"
chmod 644 "$PLIST"
run_uninstall
check "own agent: exits 0" '[ "$STATUS" -eq 0 ]'
check "own agent: the plist is removed" '[ ! -e "$PLIST" ]'
check "own agent: the app is removed" '[ ! -e "$APP" ]'
check "own agent: the collector is removed" '[ ! -e "$STATS" ]'
check "own agent: the agent is unloaded" 'grep -q "^launchctl bootout" "$CALLS"'

setup linked
echo managed >"$WORK/linked/store.plist"
ln -s "$WORK/linked/store.plist" "$PLIST"
run_uninstall
untouched "linked agent"

setup readonly
echo managed >"$PLIST"
chmod 444 "$PLIST"
run_uninstall
untouched "read-only agent"

setup none
run_uninstall
check "no agent: exits 0" '[ "$STATUS" -eq 0 ]'
check "no agent: the app is removed" '[ ! -e "$APP" ]'

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
