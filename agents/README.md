# Agents

Source: author's own (see [../docs/sources.md](../docs/sources.md) and the "Source:" line in each file).

These are cleaned, generic copies of the agents I use. Drop them into `<repo>/.claude/agents/` (ticket agents) or `~/.claude/agents/` (council agents), and put `shared-rules.md` at `<repo>/.claude/agent-rules.md`, because every ticket agent reads it first.

| File | Who launches it |
|---|---|
| `gap-finder.md`, `test-author.md`, `implementer.md`, `page-integrator.md`, `verifier.md`, `guardian.md` | A lead, through the Agent tool, at most two at a time |
| `ticket-writer.md` | The orchestrator, when it needs a new ticket |
| `council-member.md`, `council-chair.md` | The council skill, and nothing else |
| `shared-rules.md` | Nobody. It is the rules file the ticket agents read. |

Before you use them:

- Replace the placeholders (`<build script>`, the tracker and chat tool names in `ticket-writer.md`) with your own.
- `Artifact` in `disallowedTools` is the page-publishing tool in my setup. Remove it if you do not have one.
- The edge cases in `gap-finder.md` come from a time-tracking dashboard. Write your own product's list there.

The table in [../docs/agents.md](../docs/agents.md) has each agent's tools, model and when it runs.
