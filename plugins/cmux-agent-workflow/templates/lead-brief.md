# Lead brief template

The orchestrator fills this in for each ticket and saves it as `<repo>/docs/briefs/lead-<ticket>.md`. The lead's first prompt is "Read this file in full, then start." Keep it in English. Delete the sections that do not apply.

```markdown
# Lead brief: <ticket key> <one-line title>

Summary: <one line for the cmux sidebar, e.g. "lead-<ticket>: add the new column and its tests">

You are **lead-<ticket>**, the lead for this ticket, in your own cmux workspace ("<workspace title>") and worktree
(`<repo>/.claude/worktrees/<ticket>`, branch `<type>/<ticket>-<slug>` from `origin/main` at <sha>). You report to the
**orchestrator** (session name `<orchestrator session>`, cmux workspace "<orchestrator workspace>"). Reply to the
orchestrator in <language>. You coordinate; subagents do every step.

## Read first, in full

1. The ticket: <where the spec lives>.
2. Your decision registry: `<repo>/docs/decisions/<ticket>.md` (main checkout, absolute path; you write decisions and
   the subagent log there).
3. The shared lead rules: `<repo>/docs/briefs/_shared-lead-rules.md`, and `.claude/agent-rules.md` in your worktree.
4. Context: <README sections, source files, earlier decisions>.

## Goal

<What must be true at the end, in the user's terms. If there is a stretch target, say what to deliver if it is not
reachable, e.g. "the fastest you can get, and measured proof of why that is the floor".>

## Decisions already taken (do not reopen)

- <decision>, decided by <role> on <date>.
- ...

Anything not covered above is an open question. Examples of what counts:
<field names, where a query runs, rounding, texts shown to users>.

## Hard rules for this ticket

1. <e.g. Do not touch existing tests. Add new tests in new files only.>
2. <e.g. Behaviour does not change: same data, same page, same security.>
3. <e.g. Out of scope without the owner's OK: infrastructure, new permissions, policy changes.>

## What you may do without asking

- <technical choices that keep behaviour, recorded as decisions in the registry>
- <read-only production calls, with a cap: at most N calls, print only timings and counts, stop if X>
- <the council skill at most once, only for a hard design choice; justify it in the registry>

## Questions

How a question is written: <your own format. Decide what goes on the first line, whether you want options, a
recommendation, a deadline, a link to the registry entry. Write it here so every lead uses the same one.>

<Pick one:>
- Normal: send every open question to the orchestrator in the format above. Keep working on what does not depend on it.
- Overnight: no questions tonight. Take the most conservative option, keep going, and log each question under
  "Questions for tomorrow" at the end of the registry. Message the orchestrator only with "done <ticket>" or if
  something really breaks.

## How to work

- Phase order: gap-finder (start) -> test-author (tests first, synthetic data only) -> implementer -> page-integrator
  (only if the page changes) -> verifier -> guardian. At most 2 subagents at a time. Log each one in the registry
  (role, purpose, result).
- Small commits with a clear prefix and the ticket key, files staged one by one, no AI attribution, nothing under
  `docs/`. Linter floor = the current total on your branch; do not go over it.
- Sidebar: when a phase starts, run `ticket sidebar phase` with its number: 1 gap-finder, 2 tests, 3 implementer,
  4 page (skip it without a page-integrator), 5 verifier, 6 guardian. At the end, `ticket sidebar phase done`. Log
  milestones with `ticket sidebar log "..."`. Both find your workspace from your worktree; plain `cmux set-status`
  may land in another workspace when you run in the background. Never change the user's focus.
- No push, no PR, no publish, no release. The orchestrator does those with the owner's OK.

## Done means

1. <Branch green: every existing test passes untouched; linter not above the floor; verifier PASS; guardian OK.>
2. <Ticket-specific deliverables, e.g. a benchmark script committed with before/after output saved in the registry.>
3. <A human-facing doc, if any, passed through the humanizer skill.>
4. Send the orchestrator **"done <ticket>"** with: branch head SHA, suite results, verifier and guardian verdicts, the
   subagents launched, and the open questions.
```
