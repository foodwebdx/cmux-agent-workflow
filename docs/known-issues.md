# Known issues with cmux and Claude Code background sessions

Three cmux behaviours shaped how recovery and the lead views work in this setup. This page explains what happened, why, what the plugin does about it, and what is still manual. The plugin needs cmux 2.0 or later; the 0.x notes stay below because plugin 0.4.x still runs there. Versions tested: cmux 2.0.0, Claude Code 2.1.349, macOS (and cmux 0.65.2 with Claude Code 2.1.346 for the 0.x notes).

## 1. Claude tabs came back as plain shells after quitting cmux (fixed in 2.0.0)

**Upstream:** issue [#21226](https://github.com/manaflow-ai/cmux/issues/21226), fixed by [#21368](https://github.com/manaflow-ai/cmux/pull/21368). No 0.x stable release carried the fix. cmux 2.0.0 does not have the bug: after it was installed and reopened on 2026-12-16, it resumed every tab that ran Claude Code, the orchestrator included.

**What happened in 0.x.** Quitting cmux killed the Claude Code sessions in its terminals, and each left a `SessionEnd` hook waiting. On the next start cmux restored the tabs first and processed those old hooks afterwards. Each one cleared the resume command of a tab that had just been restored, so the tab came back as a plain shell instead of running `claude --resume`.

**What it broke here.** The orchestrator is an interactive session, and it is the one that runs `ticket restore`. With the bug, nothing came back until I started the orchestrator again by hand with `claude --resume orchestrator`.

**Now.** Nothing to do on cmux 2.0. Leads run as background sessions (`claude --bg`), which belong to Claude Code and survive a cmux quit, and `ticket restore` still resumes any lead that stopped and reopens its workspace.

## 2. Background leads aimed their cmux commands at the orchestrator

**Upstream:** issue [#31224](https://github.com/manaflow-ai/cmux/issues/31224), with our reproduction on cmux 0.65.2 in [this comment](https://github.com/manaflow-ai/cmux/issues/31224#issuecomment-7710960984). Related: [#31873](https://github.com/manaflow-ai/cmux/pull/31873), [#7100](https://github.com/manaflow-ai/cmux/issues/7100) and [#6780](https://github.com/manaflow-ai/cmux/pull/6780).

**What happens.** cmux finds out which terminal a command comes from through environment variables: `CMUX_TUI_TERMINAL_ID` in 2.0, `CMUX_SURFACE_ID` and `CMUX_WORKSPACE_ID` in 0.x. A background lead does not run in a cmux terminal. With Claude Code 2.1.349 it takes the environment of the `claude --bg` call (on 0.x with 2.1.346 it took the environment of the terminal that first started Claude Code's background service). Since `ticket launch` runs in the orchestrator's terminal, a lead started without care carries the orchestrator's terminal id. Checked on cmux 2.0.0 on 2026-12-16:

- With the orchestrator's terminal id, `caller` and `current` in the lead resolve to the orchestrator's workspace. A plain `cmux workspace status set`, `log append` or `notify` from the lead lands on the orchestrator's row.
- With no terminal id at all, `caller` fails and `current` resolves to the workspace the owner is looking at.

**What the plugin does.**

- `ticket launch` opens the lead's workspace first, then starts the lead with that workspace's terminal as its cmux identity and the orchestrator's ids removed, then attaches the terminal to the lead. `ticket restore` does the same when it resumes a lead. In the live check, `cmux workspace current show` inside the lead returned the lead's own workspace.
- `ticket sidebar` and the hooks always name the workspace by id.
- Messages to a lead go through Claude Code's `SendMessage`, which reaches background sessions. The watchdog asks the orchestrator to nudge a silent lead.

**Still open.** Upstream the issue stays open. A lead started by hand with `claude --bg` from another terminal still carries that terminal's id.

## 3. `claude attach` in a cmux 2 terminal opens a new session

**What happens.** A cmux 2 terminal puts cmux's own `claude` first on PATH (`$CMUX_TUI_AGENT_SHIMS/claude`), a small script that runs `cmux agent claude-wrapper` so the session gets cmux's hooks. The wrapper starts Claude Code with its own options first, `claude --mcp-config ... --settings ... attach lead-<KEY>`, and with options before it `attach` is no longer the subcommand: Claude Code opens a new, empty interactive session. Seen with plugin 0.5.1 on 2026-12-17: two leads ran in the background, but their workspaces showed these empty sessions, so they looked as if they had not started, and typing into one would have started a second lead.

**What the plugin does.**

- A lead's workspace runs `ticket attach <KEY>` as its terminal's own command. It finds the real `claude` binary (it skips `$CMUX_TUI_AGENT_SHIMS` and any script that hands over to cmux, then falls back to `~/.local/bin/claude`), waits for the lead to run, and becomes `claude attach lead-<KEY>`. `ticket` uses the same binary for its other `claude` calls.
- `ticket launch` and `ticket restore` check the workspace after opening it, and `ticket status` marks a workspace whose terminal runs some other Claude session as "stray session in workspace". The plugin does not close that session: it can hold something. Close its terminal with `cmux terminal <id> close` (closing the tab alone leaves the session running for a while).

**By hand.** To look at a lead from any cmux terminal, run `ticket attach <KEY>`, or the binary's full path, `~/.local/bin/claude attach lead-<KEY>`.

## Recovery, case by case

| Case | Today | Why |
|---|---|---|
| A lead crashes | Automatic | Claude Code's background service restarts it within about 15 seconds, same session |
| A lead goes silent (busy, no activity) | Automatic, with a cap | The watchdog asks the orchestrator to nudge it, then stops and resumes it, at most twice an hour |
| A lead loops (same call over and over) | Reported, not restarted | A hook spots 5 identical calls among the last 8; restarting would only repeat the loop |
| A lead waits on a permission | Manual, on purpose | Only the owner approves; the request reaches the orchestrator |
| cmux quits and reopens: leads | Automatic once the orchestrator runs | `ticket restore` resumes, reopens, redraws the pills and collapses the group |
| cmux quits and reopens: the orchestrator | Automatic on cmux 2.0 | cmux resumes its Claude tabs; on 0.x this was manual (bug 1) |
| The watchdog is not running | Automatic | `ticket launch` and `ticket restore` start `ticket watch` in its own workspace when it is not running |
| The plugin is updated while the watchdog runs | Automatic at the next `ticket launch` or `ticket restore` | A running watchdog keeps the code it started with. Since 0.5.3 it saves its plugin version, and those two commands stop a watchdog on another version (or one that saved none, from before 0.5.3) and start the new one in its terminal. `ticket status` flags it meanwhile. Seen after the update to 0.5.x: the watchdog still ran the 0.4.0 code |
| The Mac restarts | Like a cmux quit, once the orchestrator runs | Tested on cmux 0.65.2 on 2026-12-14: cmux reopened every workspace, interactive Claude tabs (the orchestrator included) came back as plain shells, and Claude Code's background service did not start again on login, so no background session was running. The sessions are kept, and `ticket restore` resumes them with `claude --bg --resume <id>`, the same path as a stopped lead |
