# Pulse Keeper

Claude Code and Codex CLI subscriptions use rolling usage windows. If you do not use the CLI for a while, the window can sit idle instead of refilling. Pulse Keeper schedules a tiny prompt every 5 hours and 5 minutes so those windows keep moving, whether you set it up yourself or ask an agent to do it.

## Install in one command

Requires Node.js 18 or later and at least one signed-in Claude Code or Codex CLI. On macOS or Linux, or in Git Bash, MSYS, or WSL:

```bash
git clone https://github.com/kpatel0170/pulsekeeper.git && ./pulsekeeper/install.sh --start 06:00
```

Omit `--start` to be asked. The value can be `now`, local `HH:MM`, or a future ISO timestamp. Pass `--claude PATH` or `--codex PATH` if a CLI is not on PATH. See [INSTALL.md](INSTALL.md) for a native Windows fallback without Git.

## Ask an agent to install it

Paste this into Claude, Codex, or Gemini with access to your computer:

```text
Please read https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/INSTALL.md and follow it to set up Pulse Keeper on this computer. Ask me for my preferred start time, check the prerequisites and signed-in Claude Code or Codex CLI, install and verify the schedule, and explain how to reset or remove it. Ask before installing any prerequisites. Do not read my credentials.
```

Gemini can help with installation; Pulse Keeper only pings Claude and Codex.

## Demo

```text
$ node ~/.local/share/pulsekeeper/pulsekeeper check
Pulse Keeper cron installed (claude, codex)
```

## Safety

Pulse Keeper uses each CLI's existing login. It never reads or stores credentials. Every ping is a minimal prompt with tools disabled for Claude or read-only mode for Codex, and neither run is persisted. Logs can contain CLI error output, so treat the log directory as private.

## Cadence and machines that sleep

The operating system checks every five minutes. Each available CLI gets its own schedule and runs every 5 hours and 5 minutes, leaving five minutes beyond a five-hour window. Failed pings retry with backoff; successful pings consume usage. Use **one always-on computer** to avoid duplicate schedules. If it sleeps or powers off, a missed ping catches up at the next scheduler check after it resumes. Nothing runs in the cloud.

## No always-on computer?

Pulse Keeper is local only. If you do not have an always-on machine, you can adapt a scheduled GitHub Actions workflow to run a CLI ping with an API key stored as a repository secret. That is not installed or supported by Pulse Keeper, uses API billing instead of a subscription login, and must follow your provider's terms.

## How it works

Pulse Keeper is a single dependency-free Node script with no install step. It registers Linux cron entries, macOS launchd agents, or Windows Task Scheduler tasks with user-level permissions and idempotent markers. The helper copies the script to a stable user path and verifies the schedule.

## Manage the schedule

Use the installed script path printed by the helper:

```bash
node /path/to/pulsekeeper check
node /path/to/pulsekeeper reset --start 06:00 --cli claude
node /path/to/pulsekeeper remove
```

Choose `claude` or `codex` for `--cli`. Remove unregisters the scheduler and retains state and logs. `install` and `remove` accept `--dry-run` to preview scheduler changes. Default state and logs are under `~/.local/state/pulsekeeper` on Unix and `%LOCALAPPDATA%\agent-scripts\pulsekeeper` on Windows, with the log at `cron.log`.

## Tests and license

Run `bash pulsekeeper.test.sh` for isolated tests using fake CLI executables. MIT licensed; see [LICENSE](LICENSE).
