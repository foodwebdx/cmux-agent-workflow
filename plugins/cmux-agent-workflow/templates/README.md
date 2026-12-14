# Templates

Source: author's own (see [../docs/sources.md](../../../docs/sources.md)).

| File | Use |
|---|---|
| `lead-brief.md` | The brief the orchestrator writes for each new lead. The lead's first prompt is "read this in full, then start". |
| `shared-lead-rules.md` | Rules every lead follows. Each brief points to it, so I write them once. |
| `agent-rules.md` | Rules every ticket agent reads first. `ticket start` copies it to `<repo>/.claude/agent-rules.md` if it is missing. |
| `decision-registry.md` | One per ticket: decisions, open questions, criteria to tests, the subagent log and the overnight "questions for tomorrow". |
| `tickets.md` | The story, follow-up/bug and spike templates the ticket-writer agent picks from, plus the story-point scale. |

Paths in the templates (`docs/briefs/`, `docs/decisions/`, `docs/evidence/`, `.claude/worktrees/`) are the ones I use. Change them if your repo is laid out differently, but keep the registry outside the worktree, so it survives when the worktree is removed.
