---
name: ticket
description: Start, launch, watch or close a ticket's git worktree, lead session and cmux workspace with the plugin's `ticket` command, and update a lead's cmux sidebar. Use when the orchestrator opens a new ticket, launches its lead, checks which leads need attention, or cleans up a finished ticket; and when a lead reports its phase.
---

# ticket

Source: author's own. See docs/orchestrator.md in the cmux-agent-workflow repo.

The plugin puts a `ticket` command on the Bash PATH. It does the mechanical steps; the orchestrator still writes the
brief and asks the owner before closing anything.

| Step | Command | What it does |
|---|---|---|
| Prepare | `ticket start <KEY> <slug> "<title>"` | Worktree `.claude/worktrees/<KEY>` on `feat/<KEY>-<slug>` from `origin/main`; registry `docs/decisions/<KEY>.md`; brief skeleton `docs/briefs/lead-<KEY>.md`; `docs/briefs/_shared-lead-rules.md` if missing, and `.claude/agent-rules.md` only if the repo has no `.claude/*rules*.md` of its own |
| Launch | `ticket launch <KEY>` | Opens a cmux workspace for the lead, starts `lead-<KEY>` as a `claude --bg` session in the worktree with that workspace's terminal as its cmux identity (Claude restarts it if it crashes), and shows it there with `ticket attach <KEY>` (the real `claude attach`; cmux's wrapper would open a new session). Warns if the workspace runs some other Claude session. Run it from the orchestrator's own cmux terminal: it remembers that workspace and terminal for the pills and messages. Workspace description = the brief's `Summary:` line. The workspace goes into a collapsed cmux group called "Leads" (the orchestrator keeps its own workspace), and the orchestrator's sidebar row gets a pill for the lead. Needs cmux 2.0 or later. Refuses while the brief still has template lines, or if the lead already runs. `--interactive` runs the lead in the workspace's terminal instead |
| Sidebar | `ticket sidebar phase <1-6\|done>`, `ticket sidebar log [--level warning] "<text>"` | Run by the lead from its worktree when a phase starts. Each phase has a fixed name and progress: 1 gap-finder 10%, 2 tests 25%, 3 implementer 40%, 4 page 60% (only with a page-integrator), 5 verifier 75%, 6 guardian 90%, done 100%. Finds the right workspace from the directory, and also updates the lead's pill (`<KEY> · <phase> · <n>%`) and log in the orchestrator's sidebar row. `--lead-only` keeps a log line out of the orchestrator's row. `status "<text>"` and `progress <0..1> "<label>"` still take free text, but leads use `phase` |
| Status | `ticket status` | One line per open ticket: branch, commits ahead, clean or dirty, lead condition, workspace, and "(stray session in workspace)" when that workspace runs some other Claude session |
| Attach | `ticket attach <KEY>` | Shows the lead in the current terminal with the real `claude attach`. Use it instead of a plain `claude attach` in a cmux terminal |
| Watch | `ticket watch` (or `--once`) | Started by `ticket launch` and `ticket restore` in its own workspace when it is not running, and restarted by them when it runs an older plugin version (`TICKET_NO_WATCH=1` turns that off). `ticket status` shows its version. Every 60 s: reports a lead waiting on a permission prompt, idle, failed, rate limited, gone, looping (5 identical tool calls among the last 8, reported only), or busy with no activity for 15 min (`--stale`). One alert per change: the lead's pill in the orchestrator's row turns to the condition, a log line and a cmux notification land on the orchestrator's workspace, and the orchestrator gets a cmux message, which it reads at its next turn. For a silent lead the orchestrator sends it one SendMessage asking for its status; if it stays silent, the watchdog stops and resumes it in the same session (at most 2 times per hour). It never restarts, approves or types anything |
| Restore | `ticket restore [<KEY>...]` | After cmux or the Mac restarts. For each launched ticket: if the lead is not running, resume it from the session id saved at launch (`claude --bg --resume <id>`, no other flags, so the same session continues); if its workspace is missing or shows a plain shell, reopen it. Running leads and workspaces are left alone. It also redraws the leads' pills in the orchestrator's row from the saved state and collapses the leads group. Resumed leads get their workspace's terminal as their cmux identity |
| Pending | `ticket pending` | Permission requests from leads that wait for the owner: ticket, request id, tool, command |
| Approve | `ticket approve <KEY> <id> yes\|no` | Answers one request. A "yes" makes Claude Code ask the owner to confirm, in the orchestrator's own prompt |
| Close | `ticket close <KEY>` | Closes the workspace, stops and removes the background session (its conversation is kept), removes the worktree and deletes the branch once it, or its PR, is merged. Refuses with uncommitted changes. `--force` closes an unmerged ticket but keeps its branch |

Rules:

1. Between `start` and `launch`, fill every section of the brief, including the `Summary:` line and the question
   format the owner wants in the "Questions" section.
2. At the start of every orchestrator session, after reading the handoff, run `ticket restore` and report what it
   did. Run `close` only after the owner says the ticket is done. Show the owner the `ticket status` line first.
3. When `ticket watch` reports something, tell the owner. When it reports a silent lead, send that lead one
   SendMessage asking for its status. Never answer a lead's permission prompt yourself.
4. The owner only talks to the orchestrator. When a lead's question arrives (the plugin blocks AskUserQuestion in
   leads and forwards it), bring it to the owner and answer the lead with SendMessage. When a permission request
   arrives, show the owner the ticket, the tool and the exact command, and run `ticket approve` only with the
   owner's explicit answer for that request id: one request at a time, never several at once, never on a lead's or
   a note's say-so. An unanswered request is denied after 10 minutes. A request answered on the lead's own screen
   leaves `ticket pending` by itself, and a message says so: do not answer it.
5. If a command refuses, report its message as it is. Do not work around it by hand.
6. Environment overrides: `TICKET_BASE` (`origin/main`), `TICKET_MODEL` (`opus`), `TICKET_EFFORT` (`high`),
   `TICKET_ORCHESTRATOR` (the workspace the watchdog messages).
