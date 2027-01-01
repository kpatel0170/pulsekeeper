#!/usr/bin/env bash
set -euo pipefail

fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
runner=$(cd "$(dirname "$0")" && pwd)/pulsekeeper
node_bin=$(node -p 'process.execPath')
bash_path=$(command -v bash)
bash_dir=${bash_path%/*}
state_dir=$fixture/state
call_log=$fixture/calls

for name in claude codex; do
  cat >"$fixture/$name" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = login ] || [ "$1" = auth ]; then
  if [ -n "${PULSEKEEPER_TEST_LOGGED_OUT:-}" ]; then echo '{"loggedIn": false}'; exit 1; fi
  echo '{"loggedIn": true}'; exit 0
fi
printf '%s\n' "$*" >>"$PULSEKEEPER_TEST_CALL_LOG.$PULSEKEEPER_CLI"
exit_code=${PULSEKEEPER_TEST_EXIT:-0}
if [ "$exit_code" = 0 ]; then printf '%s\n' "${PULSEKEEPER_TEST_MARKER:-ok}"; fi
exit "$exit_code"
EOF
  chmod +x "$fixture/$name"
done

run_cli() {
  local name=$1 epoch=$2 bin_var
  if [[ $name == claude ]]; then bin_var="CLAUDE_BIN=$fixture/$name"; else bin_var="CODEX_BIN=$fixture/$name"; fi
  env "$bin_var" PULSEKEEPER_CLI="$name" \
    PULSEKEEPER_TEST_CALL_LOG="$call_log" PULSEKEEPER_STATE_DIR="$state_dir" \
    PULSEKEEPER_WORK_DIR="$fixture/work" PULSEKEEPER_TIMEOUT_SECONDS=0 \
    PULSEKEEPER_NOW_EPOCH="$epoch" node "$runner" ping --cli "$name"
}

PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=17999 node "$runner" reset --start 1970-01-01T05:00:00Z
[[ -f $state_dir/start-time ]]
# The checks below are about the plain cadence, without a daily start time.
rm "$state_dir/start-time"
run_cli claude 17999
[[ ! -e $call_log.claude ]]
[[ $(<"$state_dir/next-run.epoch") -eq 18000 ]]
run_cli claude 18000
[[ $(wc -l <"$call_log.claude") -eq 1 ]]
[[ $(<"$state_dir/next-run.epoch") -eq 36300 ]]
grep -q -- '--model haiku' "$call_log.claude"
grep -q -- '--safe-mode' "$call_log.claude"
grep -q -- '--no-session-persistence' "$call_log.claude"
run_cli claude 36299
[[ $(wc -l <"$call_log.claude") -eq 1 ]]
# A late run counts from when it really ran, not from the missed time.
run_cli claude 80000
[[ $(<"$state_dir/next-run.epoch") -eq 98280 ]]

PULSEKEEPER_TEST_EXIT=9 run_cli claude 98280 && exit 1 || true
[[ $(<"$state_dir/next-run.epoch") -eq 101880 ]]
PULSEKEEPER_TEST_MARKER=not-ok run_cli claude 101880 && exit 1 || true
[[ $(<"$state_dir/next-run.epoch") -eq 109080 ]]
grep -q 'missing ok marker' "$state_dir/cron.log"
cat >"$fixture/broken" <<'EOF'
#!/usr/bin/env bash
echo 'login expired' >&2
exit 9
EOF
chmod +x "$fixture/broken"
CLAUDE_BIN="$fixture/broken" PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_WORK_DIR="$fixture/work" PULSEKEEPER_NOW_EPOCH=109080 node "$runner" ping && exit 1 || true
[[ $(<"$state_dir/next-run.epoch") -eq 123480 ]]
grep -q 'login expired' "$state_dir/cron.log"
PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=95000 node "$runner" reset --cli claude
[[ $(<"$state_dir/next-run.epoch") -eq 95000 ]]
[[ ! -e $state_dir/failures ]]

PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=17999 node "$runner" reset --start 1970-01-01T05:00:00Z --cli codex
rm "$state_dir/start-time.codex"
run_cli codex 18000
[[ $(<"$state_dir/next-run.codex.epoch") -eq 36300 ]]
grep -q -- 'gpt-6-luna' "$call_log.codex"
grep -q -- '--skip-git-repo-check' "$call_log.codex"
[[ $(<"$state_dir/next-run.epoch") -eq 95000 ]]
CLAUDE_BIN="$fixture/claude" PULSEKEEPER_STATE_DIR="$state_dir" node "$runner" triage | grep -q 'consecutive failures: 0'

# The cadence restarts at the start time each day instead of drifting later.
daily=$fixture/daily
daily_cli() {
  env TZ="${zone:-UTC}" CLAUDE_BIN="$fixture/claude" PULSEKEEPER_CLI=claude PULSEKEEPER_TEST_CALL_LOG="$fixture/daily-calls" \
    PULSEKEEPER_STATE_DIR="$daily" PULSEKEEPER_WORK_DIR="$fixture/work" PULSEKEEPER_TIMEOUT_SECONDS=0 \
    PULSEKEEPER_NOW_EPOCH="$1" node "$runner" "${@:2}"
}
daily_cli 18000 reset --start 06:00 >/dev/null
for epoch in 21600 39900 58200 76500; do daily_cli "$epoch" ping >/dev/null; done
[[ $(<"$daily/next-run.epoch") -eq 108000 ]] # 06:00 on day two, not 02:20
daily_cli 90000 reset >/dev/null
[[ $(<"$daily/start-time") == 06:00 ]]
daily_cli 90000 ping >/dev/null # asked for with `reset`, so it runs even this close to 06:00
[[ $(<"$daily/next-run.epoch") -eq 108000 ]]
[[ $(wc -l <"$fixture/daily-calls.claude") -eq 5 ]]
daily_cli 108000 ping >/dev/null
# Asleep until 04:00 on day three: no ping, because its window would cover 06:00.
daily_cli 187200 ping >/dev/null
[[ $(<"$daily/next-run.epoch") -eq 194400 ]]
[[ $(wc -l <"$fixture/daily-calls.claude") -eq 6 ]]
# Asleep through 06:00 until 09:00: ping now, then count from 09:00.
daily_cli 205200 ping >/dev/null
[[ $(<"$daily/next-run.epoch") -eq 223500 ]]
# A check that fires 45 seconds into the minute does not delay the next run.
daily_cli 280845 ping >/dev/null
[[ $(<"$daily/next-run.epoch") -eq 299100 ]]

# The start time stays at 06:00 local across a clock change.
epoch() { node -p "Date.parse('$1') / 1000"; }
daily=$fixture/dst
zone=America/New_York
daily_cli "$(epoch 2027-03-13T10:00:00Z)" reset --start 06:00 >/dev/null
daily_cli "$(epoch 2027-03-14T02:15:00Z)" ping >/dev/null
[[ $(<"$daily/next-run.epoch") -eq $(epoch 2027-03-14T10:00:00Z) ]]
unset zone

# Keep Linux scheduler integration isolated from the host crontab.
cat >"$fixture/crontab" <<'EOF'
#!/usr/bin/env bash
if [[ ${1:-} == '-l' ]]; then
  [[ -f $PULSEKEEPER_TEST_CRONTAB_IN ]] && cat "$PULSEKEEPER_TEST_CRONTAB_IN"
else
  cat >"$PULSEKEEPER_TEST_CRONTAB_OUT"
  cp "$PULSEKEEPER_TEST_CRONTAB_OUT" "$PULSEKEEPER_TEST_CRONTAB_IN"
fi
EOF
chmod +x "$fixture/crontab"
export PULSEKEEPER_TEST_CRONTAB_IN="$fixture/crontab.in"
export PULSEKEEPER_TEST_CRONTAB_OUT="$fixture/crontab.out"
touch "$PULSEKEEPER_TEST_CRONTAB_IN"

for platform in linux darwin win32; do
  for mode in claude codex both; do
    env_args=()
    case "$mode" in
      claude) env_args+=("CLAUDE_BIN=$fixture/claude") ;;
      codex) env_args+=("CODEX_BIN=$fixture/codex") ;;
      both) env_args+=("CLAUDE_BIN=$fixture/claude" "CODEX_BIN=$fixture/codex") ;;
    esac
    output=$(env "${env_args[@]}" PULSEKEEPER_PLATFORM="$platform" PULSEKEEPER_STATE_DIR="$fixture/$platform-$mode" PATH="$fixture:$PATH" node "$runner" install --start now --dry-run)
    [[ $output == *pulsekeeper* ]]
    if [[ $mode == claude ]]; then [[ $output != *pulsekeeper-codex* ]]; fi
    if [[ $mode == codex || $mode == both ]]; then [[ $output == *pulsekeeper-codex* ]]; fi
    if [[ $platform == linux ]]; then [[ $output == *'*/5 * * * *'* ]]; fi
    if [[ $platform == darwin ]]; then [[ $output == *StartInterval* ]]; fi
    if [[ $platform == win32 ]]; then [[ $output == *schtasks* ]]; fi
    check=$(env "${env_args[@]}" PULSEKEEPER_PLATFORM="$platform" PULSEKEEPER_STATE_DIR="$fixture/$platform-$mode" PATH="$fixture:$PATH" node "$runner" check --dry-run)
    [[ $check == *"Would check Pulse Keeper schedules"* ]]
    remove=$(PULSEKEEPER_PLATFORM="$platform" PULSEKEEPER_STATE_DIR="$fixture/$platform-$mode" PATH="$fixture:$PATH" node "$runner" remove --dry-run)
    if [[ $platform == darwin || $platform == win32 ]]; then [[ $remove == *pulsekeeper-codex* ]]; fi
  done
done

PATH="$fixture:$PATH" CLAUDE_BIN="$fixture/claude" CODEX_BIN="$fixture/codex" \
  PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=100000 PULSEKEEPER_PLATFORM=linux \
  node "$runner" install --start 1970-01-02T06:00:00Z --codex-start 1970-01-02T08:30:00Z >/dev/null
[[ $(<"$state_dir/next-run.epoch") -eq 108000 ]]
[[ $(<"$state_dir/next-run.codex.epoch") -eq 117000 ]]
grep -q 'BEGIN pulsekeeper$' "$fixture/crontab.out"
grep -q 'BEGIN pulsekeeper-codex' "$fixture/crontab.out"
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$state_dir" CLAUDE_BIN="$fixture/claude" CODEX_BIN="$fixture/codex" PATH="$fixture:$PATH" PULSEKEEPER_NOW_EPOCH=100000 node "$runner" check >/dev/null
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$state_dir" PATH="$fixture:$PATH" node "$runner" remove >/dev/null

for mode in claude codex; do
  if [[ $mode == claude ]]; then bin_var="CLAUDE_BIN=$fixture/$mode"; else bin_var="CODEX_BIN=$fixture/$mode"; fi
  output=$(env "$bin_var" PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/only-$mode" PATH="$fixture:$PATH" node "$runner" install --start now --dry-run)
  [[ $output == *pulsekeeper* ]]
done
if env -i PATH="$fixture/empty" PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/none" "$node_bin" "$runner" install --start now --dry-run >"$fixture/no-cli.out" 2>&1; then
  echo 'install without a CLI unexpectedly succeeded' >&2; exit 1
fi
grep -q 'no supported CLI executable found' "$fixture/no-cli.out"

# Standalone copy must run without package.json or repo files.
cp "$runner" "$fixture/standalone-pulsekeeper"
(cd "$fixture" && env -i PATH="$PATH" "$node_bin" "$fixture/standalone-pulsekeeper" --help) | grep -q 'Usage: node pulsekeeper'

# Removal must clean both identifiers even when no CLI is on PATH.
mkdir -p "$fixture/nocli-path"
cp "$fixture/crontab" "$fixture/nocli-path/crontab"
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/remove-none" PATH="$fixture/nocli-path:$bash_dir" "$node_bin" "$runner" remove >/dev/null
PULSEKEEPER_PLATFORM=darwin PULSEKEEPER_STATE_DIR="$fixture/remove-none" PATH="$bash_dir" "$node_bin" "$runner" remove --dry-run | grep -q 'pulsekeeper-codex'
PULSEKEEPER_PLATFORM=win32 PULSEKEEPER_STATE_DIR="$fixture/remove-none" PATH="$bash_dir" "$node_bin" "$runner" remove --dry-run | grep -q 'pulsekeeper-codex'

# A long PATH must not make the cron line too long, and the scheduled ping must still get all of it.
long_home=$fixture/long-home
mkdir -p "$long_home"
cat >"$long_home/claude" <<'EOF'
#!/bin/sh
if [ "$1" = auth ]; then echo '{"loggedIn": true}'; exit 0; fi
printf '%s' "$PATH" >"$HOME/seen-path"
echo ok
EOF
chmod +x "$long_home/claude"
long_path=$fixture:$PATH
for i in $(seq 100); do long_path+=:/nonexistent/tool-$i/bin; done
env -u XDG_STATE_HOME -u PULSEKEEPER_STATE_DIR -u CLAUDE_WINDOW_STATE_DIR HOME="$long_home" PATH="$long_path" \
  PULSEKEEPER_PLATFORM=linux CLAUDE_BIN="$long_home/claude" "$node_bin" "$runner" install --start now >/dev/null
[[ -z $(awk 'length > 999' "$fixture/crontab.out") ]]
cron_command=$(grep -A1 '^# BEGIN pulsekeeper$' "$fixture/crontab.out" | tail -1 | cut -d' ' -f6-)
env -i HOME="$long_home" PATH=/usr/bin:/bin /bin/sh -c "$cron_command"
[[ $(<"$long_home/seen-path") == "$long_path" ]]

# A failed crontab read must not be treated as an empty crontab and written back.
mkdir -p "$fixture/crontab-fail"
cat >"$fixture/crontab-fail/crontab" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = -l ]; then echo 'boom' >&2; exit 2; fi
touch "$PULSEKEEPER_TEST_WRITE_MARK"
EOF
chmod +x "$fixture/crontab-fail/crontab"
if PULSEKEEPER_TEST_WRITE_MARK="$fixture/crontab-written" PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/crontab-fail-state" CLAUDE_BIN="$fixture/claude" PATH="$fixture/crontab-fail:$PATH" "$node_bin" "$runner" install --start now >"$fixture/cron-fail.out" 2>&1; then
  echo 'install with failing crontab -l unexpectedly succeeded' >&2; exit 1
fi
grep -q boom "$fixture/cron-fail.out"
[[ ! -e $fixture/crontab-written ]]

# Install must refuse a signed-out CLI before it writes any schedule.
if PULSEKEEPER_TEST_LOGGED_OUT=1 PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/signed-out" CLAUDE_BIN="$fixture/claude" PATH="$fixture:$PATH" "$node_bin" "$runner" install --start now >"$fixture/signed-out.out" 2>&1; then
  echo 'install for a signed-out CLI unexpectedly succeeded' >&2; exit 1
fi
grep -q 'claude is not signed in' "$fixture/signed-out.out"
[[ ! -e $fixture/signed-out ]]

# Install run from an npx cache must schedule a stable copy, not the cache path.
data_home=$(cd "$fixture" && pwd -P)/data
mkdir -p "$fixture/_npx/abc/node_modules/pulsekeeper"
cp "$runner" "$fixture/_npx/abc/node_modules/pulsekeeper/pulsekeeper"
XDG_DATA_HOME="$data_home" PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/npx-state" CLAUDE_BIN="$fixture/claude" PATH="$fixture:$PATH" \
  PULSEKEEPER_NOW_EPOCH=100000 "$node_bin" "$fixture/_npx/abc/node_modules/pulsekeeper/pulsekeeper" install --start now >/dev/null
[[ -f "$data_home/pulsekeeper/pulsekeeper" ]]
grep -q "$data_home/pulsekeeper/pulsekeeper" "$fixture/crontab.out"
! grep -q '_npx' "$fixture/crontab.out"
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/npx-state" PULSEKEEPER_NOW_EPOCH=100000 CLAUDE_BIN="$fixture/claude" PATH="$fixture:/usr/bin:/bin" "$node_bin" "$data_home/pulsekeeper/pulsekeeper" check >/dev/null

# check must fail when a schedule is installed but no longer does anything.
health=$fixture/health
cp "$fixture/claude" "$fixture/health-claude"
: >"$PULSEKEEPER_TEST_CRONTAB_IN"
health_cli() {
  env PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$health" PATH="$fixture:$PATH" \
    PULSEKEEPER_NOW_EPOCH="$1" "$node_bin" "$runner" "${@:2}" 2>&1
}
[[ $(health_cli 100000 check || true) == *'not installed; run'* ]]
health_cli 100000 install --start now --claude "$fixture/health-claude" >/dev/null
# Codex is on PATH but was left out on purpose.
output=$(health_cli 100600 check)
[[ $output == *'cron installed (claude)'* && $output == *'codex is on this computer but not scheduled'* ]]
[[ $(health_cli 103600 check || true) == *'has not run for 60 minutes'* ]]
[[ $(PULSEKEEPER_TEST_LOGGED_OUT=1 health_cli 100000 check || true) == *'not signed in. Run `claude auth login`'* ]]
echo 2 >"$health/failures"
echo '2027-01-01T00:00:00.000Z pulsekeeper claude failed (1); retry epoch 5; OAuth token has expired' >"$health/cron.log"
[[ $(health_cli 100000 check || true) == *'the last 2 ping(s) failed (OAuth token has expired)'* ]]
rm "$health/failures"
# A run that cannot read its schedule does not count as a run.
echo junk >"$health/next-run.epoch"
health_cli 103600 ping --claude "$fixture/health-claude" >/dev/null || true
[[ $(health_cli 103600 check || true) == *'has not run for 60 minutes'* ]]
# Older scheduled copies never record a run.
rm "$health/last-run"
[[ $(health_cli 100000 check || true) == *'no record of the schedule running'* ]]
rm "$fixture/health-claude"
[[ $(health_cli 100000 check || true) == *'health-claude no longer exists'* ]]

# On macOS, a schedule file that launchd has not loaded is reported.
printf '#!/bin/sh\n[ "$1" != print ] || exit "${PULSEKEEPER_TEST_UNLOADED:-0}"\n' >"$fixture/launchctl"
chmod +x "$fixture/launchctl"
mac_cli() {
  env HOME="$fixture/mac-home" PULSEKEEPER_PLATFORM=darwin PULSEKEEPER_STATE_DIR="$fixture/mac-state" PATH="$fixture:$PATH" \
    CLAUDE_BIN="$fixture/claude" "$node_bin" "$runner" "$@" 2>&1
}
mac_cli install --start now >/dev/null
[[ $(mac_cli check) == *'LaunchAgents installed (claude)'* ]]
[[ $(PULSEKEEPER_TEST_UNLOADED=113 mac_cli check || true) == *'macOS is not running the schedule'* ]]

# A Homebrew Node is scheduled by its `opt` link, which survives upgrades.
brew=$fixture/brew
mkdir -p "$brew/opt/node/bin"
touch "$brew/opt/node/bin/node"
printf "Object.defineProperty(process, 'execPath', { value: '%s' });\n" "$brew/Cellar/node/26.0.0/bin/node" >"$fixture/brew-node.js"
output=$(PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/brew-state" CLAUDE_BIN="$fixture/claude" "$node_bin" --require "$fixture/brew-node.js" "$runner" install --start now --dry-run)
[[ $output == *"'$brew/opt/node/bin/node'"* ]]

# A start time typed without the leading zero is accepted.
PULSEKEEPER_STATE_DIR="$fixture/short-time" "$node_bin" "$runner" reset --start 6:00 >/dev/null
[[ $(<"$fixture/short-time/start-time") == 06:00 ]]

# A leading flag must not fall through to a live ping.
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$fixture/flag-first" CLAUDE_BIN="$fixture/claude" PATH="$fixture:$PATH" "$node_bin" "$runner" --dry-run install --start now | grep -q 'ping'

# The script's version must match package.json, which npm publishes.
pkg_version=$(node -p "require('$(dirname "$runner")/package.json').version")
[[ $(node "$runner" --version) == "pulsekeeper $pkg_version" ]]

echo 'pulsekeeper tests passed'
