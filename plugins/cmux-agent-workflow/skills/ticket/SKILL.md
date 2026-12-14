---
name: ticket
description: Start, launch, list or close a ticket's git worktree and cmux workspace with the plugin's `ticket` command. Use when the orchestrator opens a new ticket, launches its lead, checks which tickets are open, or cleans up a finished ticket.
---

# ticket

Source: author's own. See docs/orchestrator.md in the cmux-agent-workflow repo.

The plugin puts a `ticket` command on the Bash PATH. Run it from the repo's main checkout. It does the mechanical
steps; the orchestrator still writes the brief and asks the owner before closing anything.

| Step | Command | What it does |
|---|---|---|
| Prepare | `ticket start <KEY> <slug> "<title>"` | Worktree `.claude/worktrees/<KEY>` on branch `feat/<KEY>-<slug>` from `origin/main`, the registry `docs/<KEY>-decisions.md`, a brief skeleton `docs/briefs/lead-<KEY>.md`, and `.claude/agent-rules.md` if missing |
| Launch | `ticket launch <KEY>` | Opens the lead in a new cmux workspace without taking focus. Refuses while the brief still has template lines, or if a workspace already runs in that worktree |
| Status | `ticket status` | One line per open ticket: branch, commits ahead of the base, clean or dirty, workspace ref |
| Close | `ticket close <KEY>` | Closes the workspace, removes the worktree and deletes the branch once it is merged (or its PR is). Refuses with uncommitted changes. `--force` closes an unmerged ticket but keeps its branch |

Rules:

1. Between `start` and `launch`, fill every section of the brief. Write the question format the owner wants in its
   "Questions" section.
2. Run `close` only after the owner says the ticket is done. Show the owner the `ticket status` line first.
3. If a command refuses, report its message as it is. Do not work around it by hand.
4. Environment overrides: `TICKET_BASE` (default `origin/main`), `TICKET_MODEL` (`opus`), `TICKET_EFFORT` (`high`).
