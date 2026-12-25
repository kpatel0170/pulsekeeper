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
printf '%s\n' "$*" >>"$PULSEKEEPER_TEST_CALL_LOG.$PULSEKEEPER_CLI"
exit "${PULSEKEEPER_TEST_EXIT:-0}"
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
run_cli claude 80000
[[ $(<"$state_dir/next-run.epoch") -eq 91200 ]]

PULSEKEEPER_TEST_EXIT=9 run_cli claude 91200 && exit 1 || true
[[ $(<"$state_dir/next-run.epoch") -eq 94800 ]]
cat >"$fixture/broken" <<'EOF'
#!/usr/bin/env bash
echo 'login expired' >&2
exit 9
EOF
chmod +x "$fixture/broken"
CLAUDE_BIN="$fixture/broken" PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_WORK_DIR="$fixture/work" PULSEKEEPER_NOW_EPOCH=94800 node "$runner" ping && exit 1 || true
[[ $(<"$state_dir/next-run.epoch") -eq 102000 ]]
grep -q 'login expired' "$state_dir/cron.log"
PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=95000 node "$runner" reset --cli claude
[[ $(<"$state_dir/next-run.epoch") -eq 95000 ]]
[[ ! -e $state_dir/failures ]]

PULSEKEEPER_STATE_DIR="$state_dir" PULSEKEEPER_NOW_EPOCH=17999 node "$runner" reset --start 1970-01-01T05:00:00Z --cli codex
run_cli codex 18000
[[ $(<"$state_dir/next-run.codex.epoch") -eq 36300 ]]
grep -q -- 'gpt-5.6-sol' "$call_log.codex"
grep -q -- '--skip-git-repo-check' "$call_log.codex"
[[ $(<"$state_dir/next-run.epoch") -eq 95000 ]]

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
PULSEKEEPER_PLATFORM=linux PULSEKEEPER_STATE_DIR="$state_dir" CLAUDE_BIN="$fixture/claude" CODEX_BIN="$fixture/codex" PATH="$fixture:$PATH" node "$runner" check >/dev/null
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

echo 'pulsekeeper tests passed'
