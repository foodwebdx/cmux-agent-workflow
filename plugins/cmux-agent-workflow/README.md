# cmux-agent-workflow plugin

Source: author's own (see [../../docs/sources.md](../../docs/sources.md) and the "Source:" line in each file). The humanizer skill is a copy of [blader/humanizer](https://github.com/blader/humanizer), MIT.

Install:

```bash
claude plugin marketplace add foodwebdx/cmux-agent-workflow
claude plugin install cmux-agent-workflow@cmux-agent-workflow
```

## What it contains

| Path | What it is |
|---|---|
| `agents/` | gap-finder, test-author, implementer, page-integrator, verifier and guardian (a lead launches them, at most two at a time), ticket-writer (the orchestrator uses it) and council-member and council-chair (only the council skill uses them) |
| `bin/ticket` | `ticket start`, `launch`, `attach`, `status`, `sidebar`, `watch`, `restore`, `close`. The plugin puts it on the Bash PATH |
| `skills/ticket/` | Tells the orchestrator when and how to run `ticket` |
| `skills/council/`, `skills/humanizer/` | A council of subagents for hard questions, and the humanizer |
| `hooks/` | The PreToolUse hooks described below |
| `templates/` | Lead brief, decision registry, agent rules, shared lead rules, ticket templates, and an optional, untested launchd plist for `ticket watch` |

## The hooks

Every Bash call goes through `hooks/scripts/ask-before-outward.sh`. It returns `ask`, so Claude Code shows you the command and waits for your answer, when the command:

- runs `git push`;
- creates, merges, edits, closes or reopens a PR with `gh pr`, or marks it ready;
- creates or deletes a tag with `git tag` (listing tags does not ask);
- creates, edits, deletes or uploads to a release with `gh release`.
- comments on or reviews a PR (`gh pr comment`, `gh pr review`);
- creates, comments on, edits, closes, reopens, deletes, locks or transfers an issue with `gh issue`;
- creates, edits or deletes a gist with `gh gist`;
- writes through `gh api` (a POST, PATCH, PUT or DELETE method, or any `-f`/`-F`/`--input` fields, which make it a POST). A GraphQL read sent with `-f query=...` also asks: that is a false positive, but it only costs a click;
- answers "yes" to a lead's permission request (`ticket approve <KEY> <id> yes`).

MCP tools whose names match these patterns also ask: chat sends (`send_message`, `schedule_message` and `post_message`, but never a tool whose name says `draft`), ticket and wiki writes (Jira and Confluence create, edit, transition and comment, and generic `create_issue`, `update_issue` and `add_comment`), and page publishing (`publish_version`, `publish_files`, `edit_version`). The patterns are in `hooks/hooks.json`. Adjust them to the connectors you use.

The hook never approves anything by itself: it either asks you or stays silent and lets your normal permission rules decide. Auto mode still shows prompts that a hook forces. I have not checked what happens with `--dangerously-skip-permissions`, so do not run leads that way.

The hooks need `jq`. Without it, every call that reaches the script asks.

The owner talks only to the orchestrator, so lead status shows up in the orchestrator's sidebar row: one pill per lead, coloured by its state (working, waiting on the owner, idle, error, done), plus a log, while the lead workspaces sit in a separate collapsed group, "Leads" (`TICKET_LEADS_GROUP`). The plugin needs cmux 2.0 or later (plugin 0.4.x is the last for cmux 0.x). cmux 2 rows are short by default; the repo README lists the row settings that show the pills and the log.

A third script, `hooks/scripts/lead-questions.sh`, makes sure nothing in a lead waits on a screen the owner is not looking at. In a lead it blocks `AskUserQuestion` and forwards the questions to the orchestrator, and on `PermissionRequest` it sends the tool and command to the orchestrator and waits up to 10 minutes for `ticket approve <KEY> <id> yes|no`. While it waits, cmux marks the lead's tab as needing the owner (`cmux attention request`); the mark goes when the request is answered or times out. A "yes" goes through the outward-action hook, so the owner confirms it in the orchestrator's own Claude Code prompt. No answer means no. Claude Code still shows its own prompt on the lead's screen while the hook waits, and the first answer wins. If someone answers there, the request leaves `ticket pending`, the lead's pill goes back to "working", and the orchestrator gets a message that there is nothing to approve.

A second script, `hooks/scripts/lead-sidebar.sh`, runs on PostToolUse, SubagentStart, SubagentStop, Notification, StopFailure, Stop and SessionStart. It does nothing outside a lead (see the next paragraph). In a lead it writes a heartbeat file (`.claude/tickets/<KEY>.heartbeat`) that `ticket watch` reads, marks the lead as looping when the same tool call shows up 5 times among the last 8 (polling tools excluded), and logs each subagent start and finish, and any failure, in the lead's cmux sidebar.

Both lead scripts act only in the lead's own session. The hook's session id has to match the `SESSION_ID` in `.claude/tickets/<KEY>.env`, and the session has to be in the ticket's worktree. The lead's subagents run under its session id, so they count as the lead. Any other session in the worktree, such as the orchestrator after a `cd` there or a Claude Code someone opened by hand, gets Claude Code's normal behaviour. `ticket launch` saves the id before an interactive lead starts. For a background lead it reads the id from `claude agents` right after the launch, because `claude --bg` ignores `--session-id`. A copy of the lead under a new id, for example from `claude --bg --resume <id>` with extra flags or with `--fork-session`, does not count as the lead.

## Tests

The tests for the hooks and the `ticket` command are in the repo's [tests/](../../tests/) folder. Run `bash tests/run.sh` from the repo root. The [README](../../README.md#running-the-tests) says what each file covers and how CI runs them.

## Before you use the agents

- Replace the placeholders (`<build script>`, the tracker and chat tool names in `ticket-writer.md`) with your own.
- `Artifact` in `disallowedTools` is the page-publishing tool in my setup. Remove it if you do not have one.
- The edge cases in `gap-finder.md` come from a time-tracking dashboard. Write your own product's list there.
- Every ticket agent reads `.claude/agent-rules.md` first. `ticket start` copies it from `templates/agent-rules.md` into the repo if it is missing.

The table in [../../docs/agents.md](../../docs/agents.md) has each agent's tools, model and when it runs.
