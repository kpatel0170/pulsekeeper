# Sign in to Claude Code or Codex CLI

Pulse Keeper uses the login you already have for Claude Code or Codex CLI. You sign in once, in your own terminal. Pulse Keeper never asks for your password and never stores it.

You need at least one of these installed and signed in. Install from [Claude Code](https://code.claude.com/docs/en/quickstart) or [Codex CLI](https://github.com/openai/codex). The Claude desktop app does not add the `claude` command.

| CLI | Sign in | Check that you are signed in |
| --- | --- | --- |
| Claude Code | `claude auth login` | `claude auth status` |
| Codex CLI | `codex login` | `codex login status` |

## How to sign in

1. Open your terminal. On macOS, open Terminal. On Windows, open Command Prompt. On Linux, open your usual terminal.
2. Run the sign-in command from the table. A browser window opens. Sign in with the same account as your Claude or ChatGPT plan.
3. Run the check command from the table. It should say you are signed in.

If the check says you are not signed in, run the sign-in command again.

## Use it with Pulse Keeper

Pulse Keeper checks your login when you install it. If you are not signed in, the install stops and tells you which command to run.

Logins can expire, and nothing alerts you. Run `npx pulsekeeper@latest check` now and then. If it reports a sign-in or token error, sign in again with the same command. Pulse Keeper does not refresh your login for you.

## Rules to keep

- Do not share your login, token, or the files the CLI writes when you sign in.
- Let your AI assistant check your sign-in status, but sign in yourself. An assistant should not sign in for you.
