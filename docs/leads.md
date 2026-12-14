# Leads

A lead is a Claude Code session that owns one ticket. It runs in its own cmux workspace and its own git worktree. It coordinates and does not write code: subagents do every step, and the lead launches them, passes messages between them, records decisions and reports up.

I started with leads that also wrote code. They made many small choices on their own and marked them "[lead]" in the log, and I ended up reviewing product decisions after they were built. Now the lead only coordinates, and every open choice comes to me before it is built.

## Lifecycle

```
brief ──> read ──> gap-finder ──> test-author ──> implementer ──> verifier ──> guardian ──> "done <ticket>"
             \          (start)     (tests first)   (small commits)  (evidence)   (rules,
              \                                                                    security)
               └── open questions go up to the orchestrator at any point
```

1. Brief. The orchestrator writes a brief in English (template: [../plugins/cmux-agent-workflow/templates/lead-brief.md](../plugins/cmux-agent-workflow/templates/lead-brief.md)). It says what the ticket is, which decisions are already taken ("do not reopen"), what is still open, what the lead may do without asking, the hard rules, and what "done" means.
2. Read. The lead reads the brief, the shared lead rules ([../plugins/cmux-agent-workflow/templates/shared-lead-rules.md](../plugins/cmux-agent-workflow/templates/shared-lead-rules.md)), the agent rules, its registry and the context files the brief points to.
3. Gap-finder at the start lists what the ticket does not cover yet: criteria without a test, edge cases, open questions. They go into the registry as open questions.
4. Test-author writes one test per acceptance criterion, before the code exists, and tells the implementer what fails.
5. Implementer makes the tests pass in small commits, one topic each, suite green and linter count not above main.
6. Page-integrator wires page changes into the build, if the ticket touches the dashboard page. It is the only agent that edits the build script, and it publishes only to TEST pages.
7. Gap-finder again at the close of each phase.
8. Verifier checks each criterion with evidence it produced in that run: test names and output, command output, read-only browser screenshots. A phase does not close without its verdict.
9. Guardian reviews the branch for rules and security before anything is shown to me. It takes the test results from the verifier. Once both of them ran the full per-commit test loop in parallel, the wait doubled, and I asked what all those shells were doing.
10. The lead sends "done <ticket>" to the orchestrator with the branch head SHA, the suite results, the verifier and guardian verdicts, the subagents it used, and the open questions.

At most two subagents run at a time, all in the lead's worktree.

## The decision registry

Each ticket has one markdown file (template: [../plugins/cmux-agent-workflow/templates/decision-registry.md](../plugins/cmux-agent-workflow/templates/decision-registry.md)). It lives in the main checkout's `docs/`, outside the worktree, so it survives when the worktree is removed. It holds:

- numbered decisions (D1, D2, ...) with context, options, what was chosen, who decided and when;
- open questions waiting for me;
- a log of every subagent launched: role, purpose, result;
- in overnight mode, a "questions for tomorrow" section.

When I come back to a ticket weeks later, or a coworker picks it up, the registry tells them why the code looks the way it does.

## Questions

Anything the brief and the registry do not settle (behaviour, data shown, texts, security, scope, names of fields or tools) is an open question. The lead writes it in the registry, sends it up, and keeps working on whatever does not depend on the answer. The orchestrator collects questions from all leads and brings them to me. My answer goes back to the lead, which records it with the date.

How a question is worded and how you answer it is yours to choose. I do not publish my format here on purpose: write your own in the lead brief template ([../plugins/cmux-agent-workflow/templates/lead-brief.md](../plugins/cmux-agent-workflow/templates/lead-brief.md), section "Questions") so every lead uses the same one.

Leads never ask me on their own screen. One lead did, with a list of A/B/C/D questions, and I had to go to its workspace to answer. I asked for its questions to come through the orchestrator instead, so all of them reach me in one chat.

## Overnight mode

When I leave work running overnight I usually say "no questions tonight". The lead then:

- takes the most conservative option for each open choice, usually the one that changes the least and is easiest to undo;
- logs each one under "questions for tomorrow" at the end of the registry, with the option it took and the alternatives;
- messages the orchestrator only with "done <ticket>" or if something really breaks.

In the morning the orchestrator shows me that section first, and I confirm or reverse each choice.

## Evidence

"The docs say it works" does not count. If a lead claims a speed-up, it saves the raw output of every benchmark run, the test logs, and the diff that shows no existing test changed. The orchestrator re-runs the benchmark itself with the documented command before it shows me the numbers.

## When a lead is done

The orchestrator verifies, I decide on push and PR, and the lead stays idle until the PR merges in case review comments come in. After that, with my OK, the orchestrator closes the workspace and removes the worktree. Branches that were merged or cherry-picked get deleted.
