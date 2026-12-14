# Ticket templates

These are the three templates the ticket-writer agent picks from (see [../agents/ticket-writer.md](../agents/ticket-writer.md)). The reader is someone with no prior context: they were not in the meetings, have not seen the decision registries and do not know the team's shorthand. If they would have to ask "what does this mean?" or "how do I know I'm done?", the ticket is not finished.

Pick the template:

- A. Story: any change a user of the server or the page will see.
- B. Follow-up or bug: something found in a review, a meeting, a benchmark or production that needs a contained fix.
- C. Discovery or spike: when a requirement or decision is not settled yet, and the output is a decision and follow-up tickets.

Every heading uses `###`. Use bullets inside sections. Use Given/When/Then only for permission or UI rules (a role on or off, a blocked action, what a viewer without a role sees). For the rest, use plain bullets anyone can check.

## A. Story

```markdown
<one line: As <role>, we want <capability> so that <outcome>.>

### Origin
<date> · <source: meeting / PR review / request from the ops lead / split out of another ticket> · why now.

### Context
- Current behaviour, in plain words.
- Terms used in this ticket: <term> = <one-line meaning> (one bullet each).

### Scope
**Server**
- ...
**Page**
- ...

### Out of scope
- <item>: <why> (who decides if it comes back).

### Data and privacy rules
- No client names or people's names anywhere (code, tests, docs, this ticket).
- <the sensitive-data rule that applies, e.g. a field only for callers with a given role>.
- Tests use synthetic data only.

### Open questions
1. <question> - owner: <role> - blocks start: yes/no - recommended: <answer>.

### Release
<PR -> merge -> tag -> release -> page republish> and any order constraint.

### Done when
- <checkable criterion> (one per behaviour).
- Tests: <test files or cases that prove it>.
- No existing test is edited, skipped or deleted.
- Verified by: <CI tests | live check on a TEST page | read-only production check>.
- Released and the page republished where it applies.
- Sign-off from whoever asked for it, when they did. Merged or deployed alone is not Done.

### Related
- <ticket>: <why it matters: depends on / blocks / split out of>.
```

## B. Follow-up or bug

```markdown
### Found in
<ticket / PR / meeting / benchmark>, <date>.

### Problem
- Symptom: <what happens>.
- Where: <tool / page / file>.
- When: <condition or steps>.
- Expected: <...>. Actual: <...>.

### Suspected cause
<file / function and why>, or "unknown".

### Fix
- <2-3 bullets>.
- No change to: <what must stay the same>.

### Done when
- A test reproduces the problem and passes after the fix.
- No existing test is edited, skipped or deleted.
- Verified by: <how>.

### Ships with
<PR / release / after another ticket>.
```

## C. Discovery or spike

```markdown
### Origin and why
<date, source, what is blocked until this is settled>.

### Questions to answer
1. <question> - owner: <ops lead | finance | HR system admin | SRE | service owner>.

### Constraints
- <data, privacy, permissions, cost>.

### Timebox
<e.g. 2 days of work, or "settle before the next close">.

### Deliverable
<decision record, policy section, mockup, probe result>.

### Done when
- Every question has a written answer and who gave it.
- Follow-up tickets are drafted (list their titles).
- The deliverable is shared with the decider.
```

## Story points (Fibonacci)

| Points | Size |
|---|---|
| 1 | Simple task, at most 2 hours |
| 2 | Up to half a day |
| 3 | Up to 1 day |
| 5 | 2 to 3 days |
| 8 | 1 week (half a sprint) |
| 13 | 2 weeks (1 sprint) |
| 21 | Too big: needs analysis and must be split |

- A ticket must fit in one two-week sprint, so the maximum is 13. At 21, propose a split into 2 to 4 tickets that each deliver something on their own.
- Estimate the whole "Done when": tests, review, release, republish, live checks, and waiting for sign-off.
- A spike is estimated by its timebox.
- Give one line on why, e.g. "5: server field + page column + 2 test files, release and republish". If torn between two values, take the higher one and say what would make it smaller.
