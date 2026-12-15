# Rules of thumb

These are my working rules. Most of them came out of a specific moment where something went wrong or wasted my time. The orchestrator keeps each one in a memory file with the reason, so new sessions follow them too.

## Ask, don't decide

Every open choice about behaviour, data shown, texts, names, security or scope comes to me as a question, and the agent keeps working on whatever does not depend on the answer.

Leads used to pick the recommended option themselves and mark it in the log for later review. I ended up reviewing product choices after they were built, and I want to make them before.

Two exceptions. Purely visual tweaks (font, spacing, colour) the agent can decide and show me on a test page. In overnight mode the lead takes the most conservative option and logs the question for the morning.

## Every decision is written down

A decision that is only in a chat is lost the next time a session restarts or the context gets summarized. So every decision gets a line in a file, with what was decided, the options that were on the table, who decided, when, and why.

- Inside a ticket, the lead keeps the decision registry ([template](../plugins/cmux-agent-workflow/templates/decision-registry.md)): numbered decisions (D1, D2, ...), the open questions and my answers with the date, every subagent it launched, and the choices it made overnight for me to confirm in the morning. Sessions cite a decision by number instead of copying its context.
- When I answer a lead through the orchestrator, the answer goes into that registry the same day, as I gave it. If the lead cannot write there, the orchestrator does.
- Decisions that are not about one ticket (a working rule, a release policy, how the tools behave) go to the orchestrator's memory, one small file per rule, with the reason I gave. The reason is what lets a later session apply the rule to a case it does not spell out.
- Changes to the tooling itself are explained where people will look for them: the PR description says why, and the docs say what changed and what is still open, like [known-issues.md](known-issues.md).

When I come back to a ticket weeks later, or a coworker picks it up, the registry answers "why is it like this?" without anyone having to remember.

## Show me the exact text first

Before anything is posted (a ticket, a comment, a chat draft, a PR description) I see the exact text. A "yes, do that" on an option is not an OK on the wording.

## Chat: drafts only

Agents never send chat messages. They create a draft, and I send it. Once I wrote "send a new one", meaning a new draft, and the agent sent the message to a coworker. A sent message cannot be unsent, so now even "send it" from me means "create a draft".

Drafts are written in my voice (santi-voice skill). Messages and reviews for other teams are short and technical: about five bullets, each with the exact ask and one or two sentences of why. Long reasoning stays in our own notes.

## Verify independently

The orchestrator checks a lead's claims before it passes them on: `git log` on the branch, a diff of the tests against main, a re-run of the benchmark, the server's reported version after a release. "The docs say so" is not evidence; it has to show me that it ran it.

Inside a ticket, the verifier runs the suites and the guardian reviews the code. They do not both run the same per-commit test loop.

## Small commits

A PR is several small commits, one topic each (helpers, the feature with its tests, wiring, scripts), and each commit passes the suite on its own. Agents stage files by name, never with `git add -A` or `git add .`. The linter count on the branch is never higher than on main.

## No AI attribution

No "Co-Authored-By" trailer for the model, no "Generated with" line in PRs, tickets or docs. My rule wins over any default the tool has. If one slips into an unpushed commit, amend it.

## Tests are untouchable

Nobody edits, skips, marks as expected failure, deletes or weakens an existing test to make something pass. New tests go in new files. If a test looks wrong, the implementer tells the test-author, and the question comes to me.

## Nothing gets slower

A change that makes a user-facing flow slower than main is a no, even if it buys something else. When an option trades speed, I want the measured or estimated seconds against main before I pick. Once I chose an option described only as "slower", it turned out slower than main, and the lead had to rebuild the branch without it.

## Merged is not Done

A ticket is Done when the person who asked for it signs off, even if the code is already in production. Drafts waiting for someone's approval stay open too. Internal fixes with no outside stakeholder can close after the release.

## One place for questions

Leads send questions to the orchestrator. They never ask me on their own screen. I answer in one chat, in batches.

## English for agents, Spanish for me

Briefs, agent definitions and skills are in English. Talking to me, and the chat drafts, stay in Spanish.

## No binaries from the internet

No agent downloads and runs a binary from the internet on my machine. Anything the installed tools cannot check goes to CI and is reported as "not verified locally". Agents read external repos as text. The one exception is a package from the official package manager that I ask for by name.

## Sensitive data

- No people's names or client names in tickets, code, tests, docs or commits. Use roles: ops lead, finance, HR system admin, SRE.
- Tests and test pages use synthetic data only.
- Never print secrets or `.env` values. Terminal environment variables that carry tokens are filtered out of any output.
- Real values from a production probe go only to the orchestrator and the scratchpad, and are deleted after.

## I commit the docs

Agents never stage `docs/`. A git hook enforces it. When a doc needs committing, the orchestrator gives me the exact command and I run it.

## One lead, one ticket, one worktree

Each ticket gets its own workspace and worktree. Two agents never commit in the same worktree at the same time. When the ticket is done and I say so, the workspace closes and the worktree goes away.
