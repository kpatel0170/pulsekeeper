# Changelog

## [Unreleased]

## [1.2.0] - 2026-12-31

To update, run `npx pulsekeeper@latest install --start HH:MM` again. With a global install, run `npm i -g pulsekeeper@latest` first.

- `check` now fails when the schedule is installed but not working: signed out, failed pings, a moved Node or CLI, a stopped scheduler, or a schedule macOS has not loaded.
- `check` no longer fails for a CLI you left out of the schedule on purpose.
- With Homebrew, `brew upgrade` of Node no longer breaks the schedule.
- `install` says the computer must be awake, and `--start 6:00` works.
- Clearer messages when Node or a CLI is missing.
- On Windows, `install` and pings now work with CLIs installed by npm. `install` used to report them as not signed in.
- On Windows, pings no longer open a console window, run on battery too, and long folder names no longer stop the install.
- On Windows, `remove` no longer shows errors for tasks that were never created, and reports a task it cannot delete.
- The setup guide says who the tool is for, what to install first, and to use Command Prompt on Windows.
- The README documents `--claude-start` and `--codex-start`.

## [1.1.0] - 2026-12-31

- On Linux, `install` no longer fails with `command too long` when your `PATH` is long.
- The schedule restarts at your start time each day, so pings no longer drift later. Run `install --start HH:MM` again to update an existing install.
- A ping missed during sleep counts the next run from when it really ran. It is skipped if its window would cover the start time.
- The README explains how to pick a start time, and that weekly limits still apply.

## [1.0.1] - 2026-12-25

- Use absolute links so the npm page shows the header image and links.

## [1.0.0] - 2026-12-25

- Initial public release: schedule minimal Claude Code and Codex CLI prompts on Linux, macOS, and Windows.
- Add an interactive setup helper, agent installation guide, and credential-free scheduler tests.
- Verify a ping prints `ok` before counting it as successful.
- Add a one-line curl installer, plus README warnings and an unofficial/terms disclosure.
- Fix the curl installer's start-time prompt, resolve CLI paths for cron, and set PATH in scheduled jobs.
- A failed `crontab -l` no longer erases other cron jobs; a leading flag no longer runs a live ping.
- Publish-ready npm package: `npm i -g pulsekeeper`, plus `pulsekeeper --version`.
- `install` refuses a CLI that is not signed in, before writing any schedule. Codex model is now `gpt-6-luna`.
