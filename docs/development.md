# Start here

Pulse Keeper keeps Claude Code and Codex CLI subscription windows active with scheduled, non-persistent prompts. The project consists of one dependency-free Node.js 18 script, `pulsekeeper`, a curl installer, `install.sh`, and tests in `pulsekeeper.test.sh`.

## Repository layout

| File | Purpose |
| --- | --- |
| `pulsekeeper` | Node.js CLI and scheduler implementation. |
| `install.sh` | Installation helper. |
| `pulsekeeper.test.sh` | Isolated test suite. |
| `package.json` | Package metadata, Node requirement, and test command. |
| `README.md` | User guide and commands. |
| `INSTALL.md` | Installation instructions. |
| `docs/` | Additional documentation. |
| `CHANGELOG.md` | Record of changes. |
| `.github/workflows/ci.yml` | Continuous integration workflow. |
| `.github/workflows/release.yml` | Publishes to npm when a `v*` tag is pushed. |
| `LICENSE` | Project license. |

## How the script is organized

- `ping()` runs a CLI when its schedule is due and updates its next run and failure count.
- `reset()` sets a CLI's next run and clears its failure count.
- `scheduler(action)` manages schedules, with one branch each for Linux cron, macOS launchd, and Windows Task Scheduler.
- `signedIn()` checks CLI login status.
- `problemsFor()` lists why an installed schedule is not working, for `check`.
- `triage()` prints diagnostic information.
- `log()` appends to `cron.log`. When the file exceeds 1 MB, it keeps the newest 200 kB before appending.

The script uses a lock directory for each CLI to prevent overlapping state updates. It stores next-run times in `next-run.epoch` and `next-run.codex.epoch`, failure counters in `failures` and `failures.codex`, the daily start time in `start-time` and `start-time.codex`, and the last scheduler run in `last-run` and `last-run.codex`. A run whose window would still be open at the start time waits for the start time. A run more than one check (5 minutes) late is tested again before it pings. Commands are dispatched at the bottom of the file.

This diagram shows how the `command` value is routed to each handler.

```mermaid
flowchart TD
  command["command value"] --> ping["Run ping()"]
  command --> reset["Run reset()"]
  command --> triage["Run triage()"]
  command --> install["install"]
  command --> check["check"]
  command --> remove["remove"]
  install --> scheduler["Run scheduler(action)"]
  check --> scheduler
  remove --> scheduler
```

This diagram shows the steps `ping()` takes on each run.

```mermaid
flowchart TD
  lock{"Lock directory acquired?"} -- "Held and fresh" --> skip["Return, another run holds the lock"]
  lock -- "Acquired" --> read["Read the state file"]
  read --> due{"Now at or after next run?"}
  due -- "No, not due" --> release["Release lock"]
  due -- "Yes" --> late{"Late, and window would cross the start time?"}
  late -- "Yes" --> wait["Set next run to the start time"]
  wait --> release
  late -- "No" --> runPing["Run the CLI with runPing"]
  runPing --> result{"Output ends with ok?"}
  result -- "Yes" --> success["Set next run one interval from now and clear failures"]
  result -- "No" --> failure["Retry with backoff and add one to failures"]
  success --> write["Write state file"]
  failure --> write
  write --> logLine["Append line to cron.log"]
  logLine --> release
```

This diagram shows which schedule entries `scheduler(action)` writes on each platform.

```mermaid
flowchart TD
  scheduler["Run scheduler(action)"] --> platform{"Platform?"}
  platform -- "Linux" --> cron["Rewrite the pulsekeeper crontab block"]
  platform -- "macOS" --> launchd["Write pulsekeeper and pulsekeeper-codex plists in LaunchAgents"]
  platform -- "Windows" --> tasks["Create or delete schtasks tasks pulsekeeper and pulsekeeper-codex"]
```

## Environment overrides

- State and work directories: `PULSEKEEPER_STATE_DIR`, `PULSEKEEPER_WORK_DIR`.
- Timing: `PULSEKEEPER_INTERVAL_SECONDS`, `PULSEKEEPER_RETRY_SECONDS`, `PULSEKEEPER_TIMEOUT_SECONDS`, `PULSEKEEPER_NOW_EPOCH`.
- Platform: `PULSEKEEPER_PLATFORM`.
- Saved `PATH`: `PULSEKEEPER_PATH_FILE`, set by the Linux cron line. Cron rejects long commands, so `install` writes `PATH` to `cron-path` in the state folder and `ping` reads it.
- CLI paths and selection: `CLAUDE_BIN`, `CODEX_BIN`, `PULSEKEEPER_CLI`.
- XDG directories: `XDG_STATE_HOME`, `XDG_DATA_HOME`.

The older `CLAUDE_WINDOW_*` names are still read as aliases for the corresponding state, work, timing, and platform overrides. The script also reads `CLAUDE_WINDOW_START` for the start time.

## The npx copy

When the script runs from an npx cache, its path contains an `_npx` directory. On install, it copies itself to `${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper/pulsekeeper` and schedules that copy. On Windows, it uses the local application data directory instead. The stable copy keeps scheduled jobs working if the npx cache is cleared.

This diagram shows which path `install` schedules when the script runs from npx.

```mermaid
flowchart TD
  fromNpx{"Does the script path contain _npx?"} -- "Yes" --> copy["Copy the script to the XDG data folder, pulsekeeper/pulsekeeper"]
  copy --> stable["Schedule that stable copy"]
  fromNpx -- "No" --> own["Schedule the script where it is"]
```

## Run the tests

```sh
bash pulsekeeper.test.sh
```

The tests use fake `claude` and `codex` binaries and a fake `crontab` in a temporary directory, so they do not touch your real schedule, login, or state. The suite runs under `set -euo pipefail`, so an unhandled failing line stops it.

## Check syntax

```sh
node --check pulsekeeper
bash -n install.sh
```

## Continuous integration

On pull requests, CI runs the script syntax check and tests on Linux. macOS runs on pushes to `main`, on manual workflow runs, and on pull requests only when the `ci-macos` label is added. Windows also runs `pulsekeeper.windows-test.js`, which creates real scheduled tasks and so refuses to run outside CI. CI does not run `install.sh`.

## Make a change

1. Pick the file you need to change.
2. Write a failing test in `pulsekeeper.test.sh` when the behavior is testable.
3. Change the script.
4. Run the tests.
5. If behavior or a command changed, update `README.md`, `INSTALL.md`, or `docs/` as appropriate, and update the script's `--help` text.
6. Add a line to `CHANGELOG.md` for a user-facing change.
7. Open a pull request.

## Add a command

1. Add its name to the command list in the script.
2. Add a branch in the dispatch at the bottom of the script.
3. Update the `--help` text.
4. Add a test.
5. Add a row to the Commands table in `README.md`.

## Version and release

The script has `const version`, and `package.json` has `version`. The test suite fails if they differ, so bump both together. Update `CHANGELOG.md`. Point the pinned documentation links in `README.md` at the new tag. After the change is on `main`, push a `vX.Y.Z` tag there: `.github/workflows/release.yml` runs the tests and publishes to npm through trusted publishing, with no stored token. A new version can take a few minutes to appear on npm.

Trusted publishing is set on the npm package's access page: GitHub Actions, user `kpatel0170`, repository `pulsekeeper`, workflow `release.yml`, no environment, with `npm publish` allowed. If the publish step fails with `E404`, check those settings, then rerun the failed job.

## Design rules

- Keep the script in one file with no dependencies.
- Keep `scheduler(action)` as the only place that writes the user's cron, launchd, or Task Scheduler entries.
- Never read or store CLI credentials.
- Keep ping prompts minimal and non-persistent.
- Keep docs and `--help` in sync with behavior.

## Known gaps

- `install.sh` is not run in CI.
- macOS and Windows are only partly covered by CI. Both use stand-in CLIs, and neither has been tried on a real desktop with real Claude or Codex.
- On Windows, a folder name containing text like `%TEMP%` can break CLIs installed by npm.
- The Codex model name `gpt-6-luna` has only been run live through a proxy, not with a direct ChatGPT sign-in.
