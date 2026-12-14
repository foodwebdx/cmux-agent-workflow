# Known issues with cmux and Claude Code background sessions

Two bugs in cmux shape how recovery works in this setup. Both are cmux's; Claude Code behaves as documented. This page explains what happens, why, what the plugin does about it, and what is still manual. Versions tested: cmux 0.65.2, Claude Code 2.1.346, macOS.

## 1. Claude tabs come back as plain shells after quitting cmux

**Upstream:** issue [#21226](https://github.com/manaflow-ai/cmux/issues/21226), fixed by [#21368](https://github.com/manaflow-ai/cmux/pull/21368), merged on 2026-10-18. As of mid December 2026 the fix is only in the "Unreleased" part of the cmux changelog: the latest stable release, 0.65.2.2, carries TLS fixes and not this one.

**What happens.** When you quit cmux, it kills the Claude Code sessions running in its terminals. Each of them leaves a `SessionEnd` hook waiting to be delivered. When cmux opens again, it restores the tabs first and processes those old `SessionEnd` hooks afterwards. Each old hook clears the resume command of the tab that was just restored, the next autosave drops it, and the tab comes back as a plain shell instead of running `claude --resume`. The PR describes it as happening after two quick quits; in my tests one quit was enough for some tabs and not for others, depending on which hook arrived late.

**What it breaks here.** The orchestrator is an interactive session, so after a quit it can come back as a plain shell. Since the orchestrator is the session that runs `ticket restore`, nothing else gets restored until I start it again by hand with `claude --continue` in its workspace.

**What the plugin does.** Leads run as background sessions (`claude --bg`), which belong to Claude Code and not to a cmux terminal, so quitting cmux does not stop them. `ticket restore` resumes any lead that did stop, from the session id saved at launch, and reopens its workspace.

**Still manual.** Starting the orchestrator after a quit, until a cmux release ships the fix. Start it by name, not with `claude --continue`: `--continue` resumes the most recent conversation in the current folder, and the orchestrator's folder (the repo's main checkout) also holds other sessions, so it can land in a different one. I give the orchestrator a short name once with `/rename orchestrator` and bring it back with:

```bash
claude --resume orchestrator
```

## 2. Background sessions are tied to the terminal that started Claude Code's background service

**Upstream:** issue [#31224](https://github.com/manaflow-ai/cmux/issues/31224). Our reproduction is in [this comment](https://github.com/manaflow-ai/cmux/issues/31224#issuecomment-7710960984). Related: [#31873](https://github.com/manaflow-ai/cmux/pull/31873) (an open fix that binds a session to its view from the `attach`), [#7100](https://github.com/manaflow-ai/cmux/issues/7100), and [#6780](https://github.com/manaflow-ai/cmux/pull/6780).

**What happens.** The first `claude --bg` call starts Claude Code's background service, and that service keeps pre-started worker processes ready for new sessions. All of them inherit the environment of the terminal where that first call ran, including the `CMUX_SURFACE_ID` and `CMUX_WORKSPACE_ID` that cmux uses to know which pane an agent lives in, and a `CMUX_CLAUDE_PID` of a client process that exits right away. Every later background session takes one of those workers, so for cmux every lead lives in the orchestrator's pane, whatever workspace shows it with `claude attach`. The ids never change while the service runs, even after that first terminal is closed.

**What it breaks here.**

- A `cmux agent message` sent to a lead's workspace stays `queued` forever: the poller that would deliver it is not running for background sessions, and would watch the wrong pane anyway.
- A plain `cmux set-status` or `cmux log` from a lead lands in the orchestrator's sidebar row.
- If the orchestrator's pane is closed while the service is alive, new leads point to a pane that no longer exists, and their status goes nowhere.

**What the plugin does.**

- `ticket sidebar` finds the lead's workspace from its worktree and always passes `--workspace`.
- Messages to a lead go through Claude Code's `SendMessage`, which reaches background sessions. The watchdog cannot message a lead directly, so it asks the orchestrator to nudge it.
- Questions and permission prompts from leads are routed to the orchestrator by hooks, not by cmux messages to the lead's workspace.

**Still open.** The underlying binding is cmux's to fix. Avoid closing the orchestrator's pane while leads run in the background.

## Recovery, case by case

| Case | Today | Why |
|---|---|---|
| A lead crashes | Automatic | Claude Code's background service restarts it within about 15 seconds, same session |
| A lead goes silent (busy, no activity) | Automatic, with a cap | The watchdog asks the orchestrator to nudge it, then stops and resumes it, at most twice an hour |
| A lead loops (same call over and over) | Reported, not restarted | A hook spots 5 identical calls among the last 8; restarting would only repeat the loop |
| A lead waits on a permission | Manual, on purpose | Only the owner approves; the request reaches the orchestrator |
| cmux quits and reopens: leads | Automatic once the orchestrator runs | `ticket restore` resumes, reopens, redraws the pills and collapses the group |
| cmux quits and reopens: the orchestrator | Manual | Bug 1 |
| The watchdog is not running | Automatic | `ticket launch` and `ticket restore` start `ticket watch` in its own workspace when it is not running |
| The Mac restarts | Like a cmux quit, once the orchestrator runs | Tested on 2026-12-14: cmux reopened every workspace, interactive Claude tabs (the orchestrator included) came back as plain shells, and Claude Code's background service did not start again on login, so no background session was running. The sessions are kept, and `ticket restore` resumes them with `claude --bg --resume <id>`, the same path as a stopped lead |
