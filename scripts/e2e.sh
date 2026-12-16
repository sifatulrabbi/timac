#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

APP="$PWD/build/Timac.app"
BIN="$APP/Contents/MacOS/Timac"
CHECKS=0
PID=""

if [ ! -x "$BIN" ]; then
  echo "e2e: $APP is missing; run 'make app' first" >&2
  exit 1
fi
if RUNNING="$(pgrep -x Timac)"; then
  echo "e2e: refusing to run: Timac is already running (pid $(echo $RUNNING)) and this script did not launch it. Quit it first." >&2
  exit 1
fi

TIMAC_HOME="$(mktemp -d "${TMPDIR:-/tmp}/timac-e2e.XXXXXX")"
export TIMAC_HOME

quit_app() {
  [ -n "$PID" ] || return 0
  kill -TERM "$PID" 2>/dev/null || true
  wait "$PID" 2>/dev/null || true
  PID=""
}

cleanup() {
  local status=$?
  quit_app
  if [ "$status" -ne 0 ] && [ -f "$TIMAC_HOME/timac.log" ]; then
    echo "--- app output ---" >&2
    cat "$TIMAC_HOME/timac.log" >&2
  fi
  rm -rf "$TIMAC_HOME"
  exit "$status"
}
trap cleanup EXIT

pass() {
  CHECKS=$((CHECKS + 1))
  echo "ok $CHECKS - $1"
}

fail() {
  echo "not ok - $1" >&2
  exit 1
}

menu_bar_title() {
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $PID) to get title of menu bar item 1 of last menu bar" 2>/dev/null
}

menu_bar_state() {
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $PID) to tell menu bar item 1 of last menu bar
    set state to value of attribute \"AXValue\"
    if state is missing value then return \"\"
    return state
  end tell" 2>/dev/null
}

remaining_seconds() {
  local clock="${1##* }"
  local IFS=:
  local fields=($clock) total=0
  for field in "${fields[@]}"; do total=$((total * 60 + 10#$field)); done
  echo "$total"
}

wait_until() {
  local timeout="$1" description="$2"
  shift 2
  local deadline=$((SECONDS + timeout))
  until "$@"; do
    [ "$SECONDS" -lt "$deadline" ] || fail "$description (timed out after ${timeout}s, menu bar shows '$(menu_bar_title)')"
    sleep 0.25
  done
  pass "$description"
}

title_matches() { [[ "$(menu_bar_title)" =~ $1 ]]; }
title_is_idle() { local title; title="$(menu_bar_title)" && [ -z "$title" ]; }
state_is() { local state; state="$(menu_bar_state)" && [ "$state" = "$1" ]; }
status_item_exists() { menu_bar_title >/dev/null; }
session_saved() { [ -f "$TIMAC_HOME/session.json" ]; }
no_session_saved() { [ ! -f "$TIMAC_HOME/session.json" ]; }

saved_session_is_running() {
  jq -e '(.sequence.run // .stopwatch.run // {}) | has("runningSince")' "$TIMAC_HOME/session.json" >/dev/null
}

saved_session_is_paused() { session_saved && ! saved_session_is_running; }

history_has() {
  jq -e --arg block "$1" --arg outcome "$2" 'select(.blockName == $block and .outcome == $outcome)' \
    "$TIMAC_HOME/history.jsonl" >/dev/null 2>&1
}

launch() {
  "$BIN" >>"$TIMAC_HOME/timac.log" 2>&1 &
  PID=$!
  wait_until 10 "app launches and shows its status item" status_item_exists
}

send() {
  open -g -a "$APP" "timac://$1"
  local instances
  instances="$(pgrep -x Timac | wc -l | tr -d ' ')"
  [ "$instances" = 1 ] || fail "timac://$1 started a second Timac instead of reaching the one under test"
}

seed_data() {
  cat >"$TIMAC_HOME/settings.json" <<'JSON'
{ "menuBar": { "showsSeconds": true, "showsBlockName": true } }
JSON
  cat >"$TIMAC_HOME/routines.json" <<'JSON'
[
  {
    "id": "6D1F2C9A-0B7E-4C1A-9D55-3E2A1B0C4D01",
    "name": "E2E Relay",
    "autoAdvance": true,
    "repetition": "once",
    "blocks": [
      { "id": "6D1F2C9A-0B7E-4C1A-9D55-3E2A1B0C4D02", "name": "Alpha", "kind": "focus", "duration": 3 },
      { "id": "6D1F2C9A-0B7E-4C1A-9D55-3E2A1B0C4D03", "name": "Beta", "kind": "rest", "duration": 3 }
    ]
  }
]
JSON
}

idle_shows_no_time() {
  wait_until 3 "idle menu bar shows no time" title_is_idle
  no_session_saved && pass "idle has no saved session" || fail "idle has no saved session"
}

only_the_first_instance_runs() { [ "$(pgrep -x Timac | tr '\n' ' ')" = "$PID " ]; }

second_copy_hands_off_and_quits() {
  open -n -g -a "$APP" "timac://timer?duration=30s&name=Handoff"
  wait_until 5 "a second copy hands its URL to the running one" title_matches '^ Handoff 00:'
  wait_until 5 "the second copy quits, leaving the first running" only_the_first_instance_runs
  send "stop"
  wait_until 3 "stopping the handed-off timer returns the menu bar to idle" title_is_idle
}

timer_counts_down_pauses_resumes_and_completes() {
  send "timer?duration=12s&name=Tea"
  wait_until 3 "timer shows its name and remaining time" title_matches '^ Tea 00:1[12]$'
  session_saved && saved_session_is_running && pass "running timer is saved" || fail "running timer is saved"

  local before after
  before="$(remaining_seconds "$(menu_bar_title)")"
  sleep 2
  after="$(remaining_seconds "$(menu_bar_title)")"
  [ "$after" -lt "$before" ] && pass "countdown advances ($before -> $after)" || fail "countdown advances ($before -> $after)"
  state_is "" && pass "running tells VoiceOver nothing beyond the time" || fail "running state is '$(menu_bar_state)'"

  local first second third
  first="$(remaining_seconds "$(menu_bar_title)")"
  sleep 1.05
  second="$(remaining_seconds "$(menu_bar_title)")"
  sleep 1.05
  third="$(remaining_seconds "$(menu_bar_title)")"
  [ "$first" -gt "$second" ] && [ "$second" -gt "$third" ] \
    && pass "the visible time changes every second ($first -> $second -> $third)" \
    || fail "the visible time changes every second ($first -> $second -> $third)"

  send "pause"
  wait_until 3 "pause is saved" saved_session_is_paused
  wait_until 2 "paused tells VoiceOver it is paused" state_is "Paused"
  before="$(menu_bar_title)"
  sleep 2.5
  after="$(menu_bar_title)"
  [ "$before" = "$after" ] && pass "pause freezes the menu bar at '$after'" || fail "pause freezes the menu bar ('$before' -> '$after')"

  send "resume"
  before="$(remaining_seconds "$after")"
  wait_until 3 "resume is saved" saved_session_is_running
  sleep 2
  after="$(remaining_seconds "$(menu_bar_title)")"
  [ "$after" -lt "$before" ] && pass "resumed countdown advances ($before -> $after)" || fail "resumed countdown advances ($before -> $after)"

  wait_until 12 "completion returns the menu bar to idle" title_is_idle
  wait_until 2 "completion clears the saved session" no_session_saved
  history_has Tea completed && pass "completed timer is in history" || fail "completed timer is in history"
}

routine_crosses_a_boundary_on_its_own() {
  send "routine?name=E2E%20Relay"
  wait_until 3 "routine starts on its first block" title_matches '^ Alpha 00:0[1-3]$'
  wait_until 6 "routine advances to its second block without input" title_matches '^ Beta 00:0[1-3]$'
  history_has Alpha completed && pass "first block is in history" || fail "first block is in history"
  wait_until 6 "finished routine returns the menu bar to idle" title_is_idle
  history_has Beta completed && pass "second block is in history" || fail "second block is in history"
}

relaunch_restores_remaining_time_on_wall_clock() {
  send "timer?duration=1m&name=Relaunch"
  wait_until 3 "relaunch timer is running" title_matches '^ Relaunch (01:00|00:5[89])$'
  local before after quit_at gap
  before="$(remaining_seconds "$(menu_bar_title)")"
  quit_at=$SECONDS
  quit_app
  pgrep -x Timac >/dev/null && fail "app quit" || pass "app quit mid-session"
  session_saved && pass "session survives quitting" || fail "session survives quitting"
  sleep 4
  launch
  wait_until 3 "relaunched app restores the timer" title_matches '^ Relaunch '
  after="$(remaining_seconds "$(menu_bar_title)")"
  gap=$((before - after))
  if [ "$gap" -ge 4 ] && [ "$gap" -le $((SECONDS - quit_at + 2)) ]; then
    pass "remaining time kept running while quit ($before -> $after, ${gap}s)"
  else
    fail "remaining time kept running while quit ($before -> $after, ${gap}s, $((SECONDS - quit_at))s elapsed)"
  fi
  send "stop"
  wait_until 3 "stop returns the menu bar to idle" title_is_idle
  history_has Relaunch stopped && pass "stopped timer is in history" || fail "stopped timer is in history"
}

seed_data
launch
idle_shows_no_time
second_copy_hands_off_and_quits
timer_counts_down_pauses_resumes_and_completes
routine_crosses_a_boundary_on_its_own
relaunch_restores_remaining_time_on_wall_clock
quit_app
echo "e2e: all $CHECKS checks passed"
