---
name: pulsekeeper
description: Installs, checks, reschedules, stops, and troubleshoots Pulse Keeper, a local scheduler that sends a short prompt to the Claude or Codex CLI on a fixed cycle. Use when the user asks to install, check, change the time of, stop, or troubleshoot Pulse Keeper, or says /pulsekeeper.
---

# Pulse Keeper

This skill sets up and maintains Pulse Keeper on the person's own machine. Pulse Keeper runs the signed-in `claude` or `codex` CLI on a schedule. The skill never signs in for the person, never reads or stores credentials, and never picks a start time for them.

## Main flow

1. **Find out what the person needs.** The options are install, check, change the time, stop, or fix a failure. If it is unclear, ask one multiple-choice question.

2. **Check prerequisites.** Confirm Node.js 18 or newer (`node --version`). Confirm whether `claude` or `codex` is installed. Ask before installing anything.

3. **Sign in.** The person runs `claude auth login` or `codex login` in their own terminal. Never sign in for them. Check the result:
   - Claude: `claude auth status --json`, then read the `loggedIn` field.
   - Codex: `codex login status`. Exit code 0 means signed in.

4. **Install.**

   Ask the person for the start time. Never pick one. `<time>` is `now`, a 24-hour local `HH:MM`, or a future ISO timestamp. If they are unsure, suggest work start time plus hours until they usually hit the limit, minus 5. Then run:

   ```
   npx pulsekeeper@latest install --start <time>
   npx pulsekeeper@latest check
   ```

   Add `--dry-run` to `install` to preview without changing anything.

   To update an existing install, run `install` again with the person's start time. If their Codex plan has no five-hour limit (ChatGPT Pro, Business Premium), do not schedule it: pass only `--claude PATH`, and run `remove` first if Codex is already scheduled.

5. **Change the time.** Run:

   ```
   npx pulsekeeper@latest reset --start HH:MM --cli claude
   ```

   Use `--cli codex` for Codex. The next run is that time, then every 5 hours and 5 minutes, restarting at that time each day. The defaults are `--start now` and `--cli claude`. Warn the person that `--start now`, or no `--start`, makes the next check (within 5 minutes) send a prompt that uses quota. Ask before running it that way.

6. **Stop.** Run `npx pulsekeeper@latest remove`. State and logs are kept. Running `install` again starts it. Add `--dry-run` to preview.

7. **Troubleshoot.** Run `npx pulsekeeper@latest triage`. Read its output before sharing it, because log lines can include CLI error text. Tell the person to review it. Do not post it anywhere.

State and logs live here:
- Unix: `${XDG_STATE_HOME:-$HOME/.local/state}/pulsekeeper`
- Windows: `%LOCALAPPDATA%\agent-scripts\pulsekeeper`

The log file is `cron.log`.

## Fix a run that went wrong

| What you see | What to do |
| --- | --- |
| `install` says a CLI is not signed in | The person signs in with the command it names, then you retry `install`. |
| `check` says not installed | Run `install` with the start time the person chose. |
| `check` says a file no longer exists | An upgrade moved Node or the CLI. Run `install` again with the start time the person chose. |
| `check` says the schedule has not run | Wait 5 minutes after wake and retry. On Linux, check cron is running. WSL stops when its last window closes. |
| `check` says macOS is not running the schedule | The person allows it in System Settings > General > Login Items, then you run `install` again. |
| `executable not found` | Install the CLI, or pass `--claude /full/path` or `--codex /full/path`. |
| Log shows `missing ok marker` | The CLI exited 0 without printing `ok`. Check the CLI version and sign-in, then run `triage`. |
| Log shows a sign-in or token error after install | The person signs in again with the same command. You never refresh or store logins. |
| Machine was asleep | The missed run happens at the next check after wake, unless its window would cover the start time; then it waits for the start time. This is expected. |

## Rules

- Never sign in for the person.
- Never read, print, copy, or store credentials or tokens.
- Ask before any command that uses quota: `ping`, or `reset` with `--start now` or no `--start`.
- Never claim setup worked unless `check` passed.
- Never pick the start time for the person.
- Do not post `triage` output anywhere.

## Reply

- Lead with the answer.
- Give at most one command the person can copy.
- Keep it short.
- Use plain words. The person may not be technical.
- No em dashes.
