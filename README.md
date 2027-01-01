<img src="https://raw.githubusercontent.com/kpatel0170/pulsekeeper/v1.1.0/docs/header.svg" alt="Pulse Keeper" width="100%">

> [!WARNING]
> Pulse Keeper is an unofficial local tool that schedules real prompts through your own Claude Code or Codex CLI login. It uses subscription quota when it runs, and automation with a subscription login may conflict with your provider's terms.

## Pulse Keeper is not for you.

If you want guaranteed quota maximization, a hosted service, or a way around provider limits, this will disappoint you. Pulse Keeper does none of those things.

I built it because I kept losing track of my Claude Code and Codex CLI usage windows. I would hit a limit early, or finish a session and walk away, and then a window would sit idle or reset at a time that did not suit me. I was being held back by timing rather than by the work I had actually done. So I wrote a small local script that sends a minimal prompt every 5 hours and 5 minutes. I have been using it personally for a while, and it does the one job I wanted.

It needs your machine awake to run on time, so a sleeping laptop will delay it. Scheduled prompts are real usage, so they count against your plan, and you are responsible for following each provider's terms.

If that works for you, it is one dependency-free Node script that uses your existing CLI login.

\- [kpatel0170](https://github.com/kpatel0170)

## "The Slop Line"

Everything below this line was written by AI agents, not a human. If you can, have a developer read `pulsekeeper` before you run it.

## What you get

- **Both CLIs, one script.** Schedule Claude Code and Codex CLI from one dependency-free Node.js 18 script.
- **OS-native scheduling.** Linux cron, macOS launchd, or Windows Task Scheduler checks every five minutes. No resident daemon.
- **Minimal, verified pings.** Claude runs tool-free and non-persistent; Codex runs read-only and ephemeral. A ping succeeds only when the CLI prints `ok`.
- **Assistant-assisted install.** An AI assistant can follow [INSTALL.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/INSTALL.md), install, and verify the schedule.
- **Honest failure handling.** Failed pings back off, stay in the log, and report clearly. `check`, `reset`, and `remove` are one command each.
- **MIT licensed and local.** No account, telemetry, proxy, or credential storage.

## Install

**Is this for you?** It needs the Claude Code or Codex command-line tool on this computer, signed in with your Claude or ChatGPT account. If you only use the chat apps, you do not have it yet. Claude chat and Claude Code [share one limit](https://support.claude.com/en/articles/11145838-use-claude-code-with-your-pro-max-or-ultra-plan). ChatGPT's Instant text chats [do not count toward a limit](https://help.openai.com/en/articles/20001625-understanding-chatgpt-and-codex-shared-usage-limits).

### Let your AI assistant do it

**This schedules real CLI runs and uses real usage.** Open Claude Code or Codex CLI on this computer and paste this:

```text
Please read https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/INSTALL.md and follow it to set up Pulse Keeper on this computer. Ask me for my preferred start time, check the prerequisites and signed-in Claude Code or Codex CLI, install and verify the schedule, and explain how to reset or remove it. Ask before installing any prerequisites. Do not read my credentials.
```

The assistant explains the schedule, asks before it changes anything, and installs only for CLIs you have signed in.

### Install it yourself

1. **Install Node.js 18 or newer.** Node.js is a free program that Pulse Keeper runs on. Get it from [nodejs.org](https://nodejs.org), then open a new terminal.
2. **Install and sign in to Claude Code or Codex CLI.** You need at least one, as a terminal command. The Claude desktop app does not add the `claude` command. Install from [Claude Code](https://code.claude.com/docs/en/quickstart) or [Codex CLI](https://github.com/openai/codex), then follow [How to sign in](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/docs/sign-in.md).
3. **Open a terminal and paste this line.** On Mac or Linux, open Terminal. On Windows, open Command Prompt from the Start menu (PowerShell blocks `npx` by default). On WSL, open your Linux window. Press Enter.

   ```sh
   npx pulsekeeper@latest install --start 06:00
   ```

   The `--start` time is the first run. Later runs follow every 5 hours and 5 minutes, and the schedule restarts at that time each day, so the last gap before it is longer. With `now`, there is no daily start time. Use `06:00` (24-hour clock), `now`, or a full date like `2027-01-15T06:00`. `npx pulsekeeper@latest` runs the tool without a separate install. If it asks `Ok to proceed?`, type `y` and press Enter.

   **Picking a time:** take the time you start work, add the hours you usually last before hitting the limit, and subtract 5. If you start at 09:00 and hit the limit after 2 hours, use `06:00`: the window then resets at 11:00 instead of 14:00.

4. **Check that it worked:**

   ```sh
   npx pulsekeeper@latest check
   ```

If a CLI is installed somewhere unusual, add `--claude /full/path/to/claude` or `--codex /full/path/to/codex` to the install command.

### Other ways to install

- **Install globally with npm:** run `npm i -g pulsekeeper`, then `pulsekeeper install --start 06:00`. Update later with `npm i -g pulsekeeper@latest`.
- **Use the curl installer** on macOS, Linux, WSL, Git Bash, or MSYS:

  ```bash
  curl -fsSL https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/install.sh | bash -s -- --start 06:00
  ```

## Keep your computer awake

- **Your computer must be awake at the start time.** A closed laptop lid usually means asleep. If you open it at 09:00, the ping goes out then, much like sending your own first message. You get no head start that day.
- **WSL:** Windows stops WSL shortly after you close its last window, and pings stop with it. Keep a window open, or set up Pulse Keeper in Windows itself.

## How the schedule works

A five-hour window starts with your first message while none is open, and resets five hours later ([Claude](https://support.claude.com/en/articles/11647753-how-do-usage-and-length-limits-work), [Codex](https://help.openai.com/en/articles/20001516-managing-usage-with-gpt-6-astra-in-chatgpt-and-codex)). A ping is such a message, so it sets when the window resets.

With `--start 06:00`, pings go out at 06:00, 11:05, 16:10 and 21:15, then 06:00 again.

- Each run is 5 hours and 5 minutes after the last successful one. A run whose window would still be open at the start time waits for the start time.
- A computer that was asleep or off runs the missed ping when it wakes, and counts from then. It skips that ping if its window would still be open at the start time.
- On Windows, pings run only while you are signed in to your account.
- A failed ping retries after 1 hour, then 2, then 4, up to 5 hours and 5 minutes. The start time rule still applies.
- If a window is already open at the start time, for example after late-night work, that ping changes nothing. The schedule lines up again the next day.
- The gain is mostly an earlier first reset. While you keep working after a reset, your own next message starts the next window.

**Limits.** Pulse Keeper adds no quota. Weekly limits still apply, and using more five-hour windows reaches them sooner. A plan with no five-hour limit gains nothing: OpenAI lists ChatGPT Pro and Business Premium as weekly only (December 2026). On those plans do not schedule Codex: run `remove`, then `install` with `--claude PATH` only.

## After install

Pulse Keeper runs in the background, so you rarely need to do anything. These commands cover the few things you might change.

- **See if it still works.** Run `npx pulsekeeper@latest check` now and then, because nothing alerts you. It fails if you are signed out, the last ping failed, an upgrade moved Node or the CLI, or the schedule has stopped running.
- **After upgrading Node or a CLI,** run `install` again if `check` says a file no longer exists. This is common with nvm.
- **Update from 1.0.1 or earlier.** Run `npx pulsekeeper@latest install --start 06:00` again. This updates the scheduled copy and saves the daily start time; `reset` alone does not update the copy. With a global install, run `npm i -g pulsekeeper@latest` first.
- **Change the time.** Run `npx pulsekeeper@latest reset --start 08:00 --cli claude`. The next run happens at 08:00, then every 5 hours and 5 minutes, restarting at 08:00 each day. Use `--cli codex` for Codex CLI. If the time has already passed today, the run happens tomorrow.
- **Run it now.** Run `npx pulsekeeper@latest reset --start now --cli claude`. Without `--start`, `reset` also means `now`, so the next check (within 5 minutes) sends a prompt. That uses quota. Within 5 hours before your start time, it also leaves a window open at the start time for that day.
- **Stop it.** Run `npx pulsekeeper@latest remove`. Your state and logs stay on your computer. Run `install` again to start it back up.

If you use a global install, replace `npx pulsekeeper@latest` with `pulsekeeper`.

## Commands

Run `npx pulsekeeper@latest <command>`, or `pulsekeeper <command>` after a global install.

| Command | What it does |
| --- | --- |
| `install --start TIME` | Creates the schedule. Add `--claude-start TIME` or `--codex-start TIME` to give one CLI its own time, or `--dry-run` to preview. |
| `check` | Shows whether the schedule is installed and working. Add `--dry-run` to preview. |
| `reset [--start TIME] [--cli claude\|codex]` | Sets the next run for one CLI. Defaults: `now` and `claude`. |
| `remove` | Removes the schedule and keeps your state and logs. Add `--dry-run` to preview. |
| `ping [--cli claude\|codex]` | Runs a ping if one is due. A ping uses quota. |
| `triage` | Prints a report to share when something fails. |
| `--version` | Prints the version. |

## Known issues

- **`check` says not installed:** run `install` with your chosen start time.
- **`claude` or `codex` executable not found:** install and sign in to the CLI, or pass `--claude PATH` / `--codex PATH`.
- **Ping failed with `missing ok marker`:** the CLI exited 0 but did not print `ok`. Check the CLI version, your sign-in, and `cron.log`.
- **Login expired:** see [How to sign in](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/docs/sign-in.md).
- **Duplicate pings:** use one computer per account. Do not copy the schedule to a second machine.

## Help

If something fails, run `npx pulsekeeper triage` and attach its output to an [issue](https://github.com/kpatel0170/pulsekeeper/issues). The report shows the next run time and failure count for each CLI, the CLI paths and versions, and the last 20 log lines. Your home folder appears as `~`. Read it before you post it, because log lines can include CLI error text.

## Documentation

- [INSTALL.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/INSTALL.md): install steps for an AI assistant.
- [docs/sign-in.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/docs/sign-in.md): how to sign in to Claude Code and Codex CLI.
- [docs/development.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/docs/development.md): how the code is organized, how to run tests, and how to make a change.
- [skills/pulsekeeper/SKILL.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/skills/pulsekeeper/SKILL.md): an assistant skill for installing and managing Pulse Keeper. Copy it to your assistant's skills folder, for example `~/.claude/skills/pulsekeeper/SKILL.md`.
- [CHANGELOG.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/CHANGELOG.md): what changed in each version.

## Contributing

Start with [docs/development.md](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/docs/development.md). In short:

1. Clone the repo and run the tests with `bash pulsekeeper.test.sh`.
2. Make your change. If behavior changes, update the docs and the `--help` text in the same change.
3. Open a pull request. CI runs on Linux. Add the `ci-macos` label to run macOS too.

Found a bug or have an idea? [Open an issue](https://github.com/kpatel0170/pulsekeeper/issues).

## License

[MIT](https://github.com/kpatel0170/pulsekeeper/blob/v1.1.0/LICENSE). Claude Code and Codex CLI belong to their respective owners. Anthropic and OpenAI are trademarks of their owners.
