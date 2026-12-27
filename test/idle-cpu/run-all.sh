#!/usr/bin/env bash
# idle-cpu: the menu-bar app must cost next to nothing while nothing changes.
#
# WHY THIS EXISTS (2026-12-28). An observer on the status button's
# effectiveAppearance called render(), render() set a new image, the status
# item redrew its copies, and AppKit setting the appearance for that drawing
# fired the observer again. The installed app used a full processor core for
# three days before anyone looked; every fixture suite stayed green, because
# none of them runs the app. A build with the observer measured 14.7 s of
# processor in 15 s here; without it, 0.00 s.
#
# The check launches a scratch build under a bundle id of its own (the app
# terminates other running copies of its real id, and a test must never take
# over the copy somebody is using), lets it settle, then reads the processor
# time it adds over a quiet window.
#
#   bash test/idle-cpu/run-all.sh            build a scratch copy and check it
#   APP=/path/to/X.app bash test/idle-cpu/run-all.sh   check that bundle as it is
#
# Exit 0 pass, 1 fail, 77 skipped (no window server to draw a status item in).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SETTLE="${IDLE_CPU_SETTLE:-6}"     # seconds before the first reading
WINDOW="${IDLE_CPU_WINDOW:-10}"    # seconds measured
LIMIT_CS="${IDLE_CPU_LIMIT_CS:-200}"  # centiseconds allowed in the window

work="$(mktemp -d "${TMPDIR:-/tmp}/usage-meter-idle.XXXXXX")" || exit 1
pid=""
cleanup() {
  [ -n "$pid" ] && kill "$pid" 2>/dev/null
  rm -rf "$work"
}
trap cleanup EXIT

app="${APP:-}"
if [ -z "$app" ]; then
  APP_NAME="Usage Meter Idle Check" bash "$ROOT/build.sh" --force --out "$work" >"$work/build.log" 2>&1 || {
    echo "FAIL  the scratch build did not finish:"; tail -5 "$work/build.log"; exit 1
  }
  app="$work/Usage Meter Idle Check.app"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.example.usage-meter-idle-check' \
    "$app/Contents/Info.plist" || { echo "FAIL  could not rename the scratch bundle"; exit 1; }
  codesign -s - -f "$app" >/dev/null 2>&1 || { echo "FAIL  could not sign the scratch bundle"; exit 1; }
fi
exe="$app/Contents/MacOS/UsageMeter"
[ -x "$exe" ] || { echo "FAIL  no executable at $exe"; exit 1; }

# "M:SS.cc" or "H:MM:SS.cc" from ps, as centiseconds.
cputime_cs() {
  ps -o cputime= -p "$1" 2>/dev/null | awk '{
    n = split($1, p, ":"); s = 0
    for (i = 1; i <= n; i++) s = s * 60 + p[i]
    printf "%d\n", s * 100 + 0.5
  }'
}

"$exe" >"$work/app.log" 2>&1 &
pid=$!
sleep "$SETTLE"
if ! kill -0 "$pid" 2>/dev/null; then
  echo "SKIP  the app did not stay up (no window server here?):"; tail -3 "$work/app.log"
  pid=""
  exit 77
fi
before="$(cputime_cs "$pid")"
sleep "$WINDOW"
after="$(cputime_cs "$pid")"
if [ -z "$before" ] || [ -z "$after" ]; then
  echo "FAIL  the app went away while it was being measured"; exit 1
fi
used=$(( after - before ))
if [ "$used" -gt "$LIMIT_CS" ]; then
  echo "FAIL  idle app used $used centiseconds of processor in ${WINDOW} s (limit $LIMIT_CS)"
  exit 1
fi
echo "PASS  idle app used $used centiseconds of processor in ${WINDOW} s (limit $LIMIT_CS)"
