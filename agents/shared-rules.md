# Shared rules for the ticket agents

Source: author's own, written for a private project and cleaned for this repo. See docs/sources.md.

Every agent definition in this folder repeats these rules in short form. This file is the reference copy: put it at
`<repo>/.claude/agent-rules.md`. Adapt the commands and paths to your stack; keep the rules.

1. Never decide on your own. When a choice is not settled by the ticket, the decision registry or the code, write it
   down as an open question, in the format your lead's brief sets, and send it to your lead. The lead escalates to the
   orchestrator, who asks the owner. Keep working on something else meanwhile.
2. No AI attribution anywhere: no Co-Authored-By or "Generated with" lines in commits, PRs, tickets or comments.
3. Small commits, each with the test suite green and no new linter findings (compare the linter total on main and on
   your branch).
4. Stage files by name. Never `git add -A`, `git add --all`, `git add .` or anything under `docs/`. The owner commits
   `docs/`.
5. Merging deploys to production: never merge, push to main or deploy. Only the owner approves that.
6. The production page is published only by the orchestrator, always to the same URL, and only with the owner's OK.
   Tests use separate TEST pages.
7. Files the business team owns (templates, exports) never go into the repo. Do not read them unless your task says so.
8. No money values, no health details (only the type of absence), no people's or client names in tickets, code, tests
   or docs. Never print tokens or `.env` values (filter `env` output; terminal variables such as `CMUX_*` can carry
   tokens).
9. Do not touch the issue tracker, wiki, shared docs or chat. Chat messages are drafts, written only when the owner
   asks.
10. The product's approval rules apply to agents: a model never approves, rejects or executes a change that needs a
    human approver, and nobody approves their own. In the cmux browser you may open, load, navigate and take
    screenshots, but never press buttons that write, approve, reject or apply data.
11. Never edit, skip, mark as expected failure, delete or weaken an existing test to make something pass. New tests go
    in new files.
12. Never download or run binaries from the internet. If a check needs a tool that is not installed, report it as
    "not verified locally" and leave it to CI.
13. Record every decision and its evidence in the ticket's decision registry (through your lead), so the work can be
    reviewed later.
