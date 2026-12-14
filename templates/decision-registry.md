# Decision registry template

One file per ticket, at `<repo>/docs/decisions/<ticket>.md` in the main checkout. The lead writes it. If the lead's permissions block a write, the orchestrator writes the owner's decisions in for it. Keep it local or commit it yourself; agents never stage it.

```markdown
# <ticket key>: decisions and log

Brief: `docs/briefs/lead-<ticket>.md` · Branch: `<branch>` · Worktree: `.claude/worktrees/<ticket>`

## Status

- Phase: <n of m, name>
- Last update: <date time>
- Branch head: <sha>

## Decisions

### D1 <short title> (<date>, decided by <role>)

- Context: <why this came up, with file:line or criterion>
- Options: (a) ... (b) ... (c) ...
- Chosen: (a), because ...
- Commit: <sha>, if any

### D2 ...

## Open questions

### P1 <question on one line>

- Context: ...
- <the question, in the format your brief sets>
- Blocks: <what waits on it> / Does not block: <what continues>
- Sent to the orchestrator: <date time>

## Criteria -> tests

| Criterion | Test | Status |
|---|---|---|
| <criterion 1> | `tests/test_x.py::test_criterion_1` | PASS |

## Subagent log

| # | Agent | Purpose | Result | Date |
|---|---|---|---|---|
| 1 | gap-finder | start of phase 1 | 6 gaps, 2 became P1, P2 | <date> |
| 2 | test-author | tests for criteria 1-5 | 9 tests, 9 failing as expected | <date> |

## Evidence

- `docs/evidence/<ticket>/<phase>/index.html`: verifier page for phase <n>
- Raw benchmark output, test logs, untouched-tests diff: <paths>

## Questions for tomorrow (overnight mode only)

| # | Question | Option taken (most conservative) | Alternatives | Why |
|---|---|---|---|---|
| Q1 | ... | ... | ... | ... |
```
