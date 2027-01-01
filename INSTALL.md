# Install Pulse Keeper

> [!WARNING]
> Pulse Keeper is an unofficial local tool that schedules real prompts through the person's Claude Code or Codex CLI login. It uses subscription quota, and automated access with a subscription login may conflict with provider terms. Tell the person before installing.

1. Check that `node --version` is 18 or later and whether `claude` and `codex` are on PATH. If a prerequisite is missing, ask before installing it. A desktop app is not enough: the `claude` or `codex` command must run in the terminal.

   | CLI | Official source | Sign in (the person runs it) | Status check |
   | --- | --- | --- | --- |
   | Codex CLI | https://github.com/openai/codex (npm `@openai/codex`) | `codex login` | `codex login status` exits 0 when signed in, or 1 with `Not logged in` |
   | Claude Code | https://github.com/anthropics/claude-code (npm `@anthropic-ai/claude-code`) | `claude auth login` | `claude auth status --json` reports `loggedIn` as `true` |

2. Ask the person to run the sign-in command for each CLI in their own terminal, then run its status check. Never sign in for the person or read, display, copy, or store credentials. If the person cannot sign in, stop and say sign-in is required. A token can expire later; a failed ping appears in `cron.log`. Ask the person to sign in again with the same command.

3. First tell the person the computer must be awake at the start time. A closed laptop lid usually means asleep, and then there is no head start that day. On WSL, pings also stop when the last WSL window closes. Then ask the person for a start time: `now`, local `HH:MM`, or a future ISO timestamp. Do not choose one. If they are unsure, suggest: the time they start work, plus the hours they usually last before hitting the limit, minus 5 (09:00 start, limit after 2 hours: `06:00`). An `HH:MM` or ISO time also restarts the schedule at that time each day. If their Codex plan has no five-hour limit (ChatGPT Pro, Business Premium), do not schedule it: pass only `--claude PATH`, and run `remove` first if Codex is already scheduled. To update an existing install, run `install` again. Run `npx pulsekeeper@latest install --start <time>`, then `npx pulsekeeper@latest check`. If a CLI is not on PATH, pass `--claude PATH` or `--codex PATH`. Use `--dry-run` to preview. The npx install copies a stable script to `${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper/pulsekeeper`; the schedule uses that copy.

4. If preferred, use an alternative:
   - Global install: `npm i -g pulsekeeper`, then `pulsekeeper install --start <time>`.
   - Curl installer: `curl -fsSL https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/install.sh | bash -s -- --start <time>`.

   For WSL, cron must run in the Linux environment. Native Windows uses Task Scheduler, which runs only while the person is signed in. If PowerShell says running scripts is disabled, use `npx.cmd` in place of `npx`.

5. Report the check result, scheduled CLIs, script path, and state and log paths. Say that sleep or power off delays a ping until the next scheduler check, and that a late ping is skipped if its window would cover the start time. Give the reset command, `reset --start <time> --cli claude|codex`, and the remove command, `remove`, which keeps state and logs. Say that nothing alerts them if pings stop, so they should run `check` now and then. Report any failure; never say setup succeeded if a step failed.

6. If `check` fails, it says why. Follow that message. If that does not fix it, or a ping fails, run `npx pulsekeeper@latest triage`. It prints the platform, Node version, CLI paths and versions, next run time, consecutive failures, and the last 20 log lines. Your home directory shows as `~`. Log lines can include CLI error text, so the person must review the output before sharing it.

State and logs are in `${XDG_STATE_HOME:-$HOME/.local/state}/pulsekeeper` on Unix and `%LOCALAPPDATA%\agent-scripts\pulsekeeper` on Windows. The log is `cron.log`.
