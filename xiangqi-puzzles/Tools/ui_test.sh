#!/bin/bash
# Runs one UI test in the simulator, for GitHub's Mac runners.
#   Tools/ui_test.sh <test name> <output folder> [times]
# The test name may include its class. DEVICE picks the iPhone, and CLEAN_STATUS_BAR=1 shows a
# full battery and 9:41, for App Store screenshots.
# It stops well before a stalled machine is lost along with its logs, and records what the
# app and the machine were doing, so that a stall can be put down to one or the other.
set -uo pipefail
test=$1 out=$2 times=${3:-1}
[[ $test == */* ]] || test=SolvePuzzleUITests/$test
repeat=; [ "$times" -gt 1 ] && repeat="-test-iterations $times"
mkdir -p "$out"
project=(-project XiangqiPuzzles.xcodeproj -scheme XiangqiPuzzles -derivedDataPath "$out/../build")
device=$(xcrun simctl list devices available | grep -Eo "${DEVICE:-iPhone [^(]*[^( ]} \([0-9A-F-]{36}\)" | head -1 | grep -Eo '[0-9A-F-]{36}')

usage() {
  local app
  app=$(ps axo pid=,rss=,%cpu=,comm= | awk '/XiangqiPuzzles.app\/XiangqiPuzzles$/ {print "app " int($2/1024) " MB " $3 "% CPU"; exit}')
  echo "USAGE $(date -u +%T) ${app:-app not running} | load $(sysctl -n vm.loadavg) | swap $(sysctl -n vm.swapusage | awk '{print $6}') | free $(memory_pressure -Q | tail -1 | awk '{print $NF}')"
}

# Runs a command, giving up after some seconds.
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }

# Build and start the simulator first, so that neither competes with the test.
echo "Cores $(sysctl -n hw.ncpu), memory $(($(sysctl -n hw.memsize) / 1073741824)) GB"
limit 600 xcodebuild build-for-testing "${project[@]}" -destination "id=$device" CODE_SIGNING_ALLOWED=NO \
  > "$out/build.log" 2>&1 || { grep -E 'error:' "$out/build.log" | sort -u | head -9 | sed 's/^/::error::/'; exit 1; }
limit 300 xcrun simctl bootstatus "$device" -b | tail -1
if [ -n "${CLEAN_STATUS_BAR:-}" ]; then
  limit 60 xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularMode active --cellularBars 4
fi
usage

limit $((240 + 150 * times)) xcodebuild test-without-building "${project[@]}" -destination "id=$device" \
  -only-testing:"XiangqiPuzzlesUITests/$test" $repeat \
  -resultBundlePath "$out/Tests.xcresult" > "$out/test.log" 2>&1 &
run=$!
ticks=0
while kill -0 $run 2>/dev/null; do
  sleep 5
  ticks=$((ticks + 1))
  [ $((ticks % 3)) = 0 ] && usage
done
wait $run
status=$?
grep -E "Test Case.*(passed|failed)|error:|Checking .Expect" "$out/test.log" | tail -40
if [ $status != 0 ]; then
  echo "::error::$test ended with status $status (142 means it ran out of time)"
  tail -5 "$out/test.log"
  usage
  ps axo rss,%cpu,comm -m | head -12
  pid=$(pgrep -f 'XiangqiPuzzles.app/XiangqiPuzzles$' | head -1)
  [ -n "$pid" ] && limit 40 sample "$pid" 2 -mayDie 2>/dev/null | head -120
  limit 30 xcrun simctl io "$device" screenshot "$out/stalled.png"
fi
[ -d "$out/Tests.xcresult" ] && limit 90 xcrun xcresulttool export attachments --path "$out/Tests.xcresult" --output-path "$out/screenshots"
rm -rf "$out/Tests.xcresult"
exit $status
