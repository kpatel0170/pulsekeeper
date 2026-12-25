# Agent installation guide

These instructions are for an agent helping a person install Pulse Keeper locally. Claude, Codex, or Gemini can perform the setup. Pulse Keeper schedules Claude Code and Codex CLI only.

1. Explain that the scheduler runs small prompts using the person's existing subscription, and recommend one always-on computer. Ask which local start time they prefer: `now`, `HH:MM`, or a future ISO timestamp. Do not pick a time for them.
2. Detect the OS and check `node --version` is at least 18. Find `claude` and/or `codex` on PATH and confirm with the person that each CLI is signed in, or use its non-secret status command if available. Do not read, display, copy, or store credentials. Install only CLIs confirmed signed in. If a prerequisite is missing, ask before installing it; otherwise explain what is needed and stop.
3. Download the public script from `https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/pulsekeeper` into a stable user-owned location. Do not require Git. On macOS and Linux, for example:

   ```sh
   mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper"
   curl -fsSL https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/pulsekeeper -o "${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper/pulsekeeper"
   chmod +x "${XDG_DATA_HOME:-$HOME/.local/share}/pulsekeeper/pulsekeeper"
   ```

   On native Windows PowerShell:

   ```powershell
   $dir = Join-Path $env:LOCALAPPDATA 'pulsekeeper'
   New-Item -ItemType Directory -Force -Path $dir | Out-Null
   $script = Join-Path $dir 'pulsekeeper'
   Invoke-WebRequest https://raw.githubusercontent.com/kpatel0170/pulsekeeper/main/pulsekeeper -OutFile $script
   ```

   For WSL, use its Linux environment and ensure cron runs there. Git Bash or MSYS can use the repository's `install.sh`; a native Windows Node installation uses Task Scheduler.
4. Run `node <installed-script> install --start <chosen-time>`, then `node <installed-script> check`. Pass `--claude <path>` and/or `--codex <path>` to both commands if needed. If an installed CLI is not signed in, arrange for only confirmed signed-in CLIs to be visible to the installer, or stop and ask the person to sign in. Do not silently schedule it. Use `--dry-run` on install to preview scheduler changes if desired. Do not use sudo without asking.
5. Report the check result, installed script and state/log paths, and which CLIs were scheduled. Explain that sleep or poweroff delays a ping until the next scheduler check, and that `node <installed-script> reset --start <time> --cli claude` (or `codex`) changes a schedule. `node <installed-script> remove` unregisters the scheduler and retains state and logs. Report any failure instead of claiming setup succeeded.

Default state and logs are under `${XDG_STATE_HOME:-$HOME/.local/state}/pulsekeeper` on Unix and `%LOCALAPPDATA%\agent-scripts\pulsekeeper` on Windows; the log is `cron.log`. Existing environment overrides can change these paths.
