#!/usr/bin/env bash
set -euo pipefail

usage() { printf '%s\n' 'Usage: ./install.sh [--start TIME] [--claude PATH] [--codex PATH]' 'TIME is now, local HH:MM, or a future ISO timestamp.'; }
start=''
claude=${CLAUDE_BIN:-}
codex=${CODEX_BIN:-}
while [ "$#" -gt 0 ]; do
  case "$1" in
    --start|--claude|--codex)
      option=$1
      if [ "$#" -lt 2 ] || [ -z "$2" ] || [[ $2 == --* ]]; then printf 'Missing value for %s\n' "$option" >&2; exit 1; fi
      case "$option" in --start) start=$2 ;; --claude) claude=$2 ;; --codex) codex=$2 ;; esac
      shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 1 ;;
  esac
done
if ! command -v node >/dev/null 2>&1 || ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 18 ? 0 : 1)'; then
  printf 'Pulse Keeper needs Node.js 18 or newer. Found: %s.\n' "$(node --version 2>/dev/null || echo none)" >&2
  printf '%s\n' 'Get it from https://nodejs.org, open a new terminal, then run this again.' >&2; exit 1
fi
if [ -n "$claude" ]; then
  if ! command -v "$claude" >/dev/null 2>&1; then printf 'Claude executable not found: %s\n' "$claude" >&2; exit 1; fi
  claude=$(command -v "$claude")
elif command -v claude >/dev/null 2>&1; then claude=$(command -v claude); fi
if [ -n "$codex" ]; then
  if ! command -v "$codex" >/dev/null 2>&1; then printf 'Codex executable not found: %s\n' "$codex" >&2; exit 1; fi
  codex=$(command -v "$codex")
elif command -v codex >/dev/null 2>&1; then codex=$(command -v codex); fi
if [ -z "$claude" ] && [ -z "$codex" ]; then
  printf '%s\n' 'Neither the claude nor the codex command was found. The Claude desktop app does not include it.' \
    'Install and sign in to one, open a new terminal, then run this again:' \
    'https://code.claude.com/docs/en/quickstart or https://github.com/openai/codex' >&2; exit 1
fi
if [ -z "$start" ]; then
  printf 'Start time (now, local HH:MM, or future ISO timestamp): '
  if ! read -r start </dev/tty; then printf '%s\n' 'No terminal to ask for a start time; pass --start TIME.' >&2; exit 1; fi
  if [ -z "$start" ]; then printf '%s\n' 'A start time is required.' >&2; exit 1; fi
fi
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
dest_dir=${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper
mkdir -p "$dest_dir"
if [ -f "$0" ] && [ -f "$source_dir/pulsekeeper" ]; then
  if [ "$source_dir/pulsekeeper" != "$dest_dir/pulsekeeper" ]; then cp "$source_dir/pulsekeeper" "$dest_dir/pulsekeeper.new"; fi
else
  url=https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/pulsekeeper
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest_dir/pulsekeeper.new"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest_dir/pulsekeeper.new" "$url"
  else
    printf '%s\n' 'curl or wget is required to download Pulse Keeper.' >&2; exit 1
  fi
fi
[ -f "$dest_dir/pulsekeeper.new" ] && mv "$dest_dir/pulsekeeper.new" "$dest_dir/pulsekeeper"
chmod +x "$dest_dir/pulsekeeper"
script=$dest_dir/pulsekeeper
# Native Windows Node needs Windows paths when invoked from Git Bash or MSYS.
if [ "$(node -p 'process.platform')" = win32 ] && command -v cygpath >/dev/null 2>&1; then
  script=$(cygpath -w "$script")
  [ -z "$claude" ] || claude=$(cygpath -w "$claude")
  [ -z "$codex" ] || codex=$(cygpath -w "$codex")
fi
cli_args=()
[ -z "$claude" ] || cli_args+=(--claude "$claude")
[ -z "$codex" ] || cli_args+=(--codex "$codex")
node "$script" install --start "$start" "${cli_args[@]}"
node "$script" check "${cli_args[@]}"
if [ "$(node -p 'process.platform')" = win32 ]; then
  state_dir="${PULSEKEEPER_STATE_DIR:-${CLAUDE_WINDOW_STATE_DIR:-${LOCALAPPDATA:-$HOME/AppData/Local}\\agent-scripts\\pulsekeeper}}"
else
  state_dir="${PULSEKEEPER_STATE_DIR:-${CLAUDE_WINDOW_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/pulsekeeper}}"
fi
printf '\nScript: %s\nState and log directory: %s (cron.log)\n' "$script" "$state_dir"
for name in claude codex; do
  if [ "$name" = claude ] && [ -n "$claude" ]; then
    printf 'Reset claude: node "%s" reset --start TIME --cli claude\n' "$script"
  elif [ "$name" = codex ] && [ -n "$codex" ]; then
    printf 'Reset codex: node "%s" reset --start TIME --cli codex\n' "$script"
  fi
done
printf 'Check it still works: node "%s" check\n' "$script"
printf 'Remove: node "%s" remove\n' "$script"
