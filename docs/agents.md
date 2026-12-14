# Agents

Leads launch these as subagents with Claude Code's Agent tool. The definitions are markdown files with frontmatter. Installing the plugin adds them, or you can copy them into `<repo>/.claude/agents/`. Cleaned copies are in [../plugins/cmux-agent-workflow/agents/](../plugins/cmux-agent-workflow/agents/). In my project their names start with a short project prefix, like `xx-verifier`.

Each one restates the shared rules in its body, and [../plugins/cmux-agent-workflow/templates/agent-rules.md](../plugins/cmux-agent-workflow/templates/agent-rules.md) is the reference copy. I repeat the rules in every file because a subagent only sees its own definition and the brief it gets, so a rule that lives only in the lead's brief never reaches it.

## Ticket agents

| Agent | Role | Tools | Model | When it runs |
|---|---|---|---|---|
| gap-finder | Lists what is missing: criteria without code or tests, edge cases, questions only the business can answer. Reports to the lead. | Everything except Edit, Write, NotebookEdit and the page-publishing tool. It cannot change files. | Opus, high effort | At the start and at the close of each phase |
| test-author | Writes the tests first, one per acceptance criterion, keeps a criterion-to-test table, tells the implementer what fails. Edits only test folders. Synthetic data only. | Everything except the page-publishing tool | Opus, high effort | Before implementation, and again while it runs |
| implementer | Makes the tests pass in small commits. If a test looks wrong, it tells the test-author; it never edits the test itself. | Everything except the page-publishing tool | Opus, high effort | After the tests exist |
| page-integrator | The only agent that edits the page build script and the page's capabilities manifest. Wires each ticket's page module into the build, runs the page tests, publishes TEST pages. | All tools | Opus, high effort | When a ticket changes the dashboard page |
| verifier | Checks each criterion PASS / FAIL / NOT TESTABLE YET with evidence it produced in this run: tests, command output, read-only browser screenshots. | Everything except Edit, NotebookEdit and the page-publishing tool. It may Write, but only into the ticket's evidence folder. | Opus, high effort | To close every phase |
| guardian | Reviews the branch before I am asked for an OK: no AI attribution, no `docs/` in the diff, no sensitive data exposed, approval rules intact. Runs the code-review and security-review skills and merges their findings, marked CONFIRMED or PLAUSIBLE. | Everything except Edit, Write, NotebookEdit and the page-publishing tool | Opus, high effort | Before every PR and before anything goes outside |
| general-purpose (built in) | Drafting (agendas, proposals, chat drafts), profiling, one-off research | Inherits | Inherits | When no specialised agent fits |

## Orchestrator agents

| Agent | Role | Tools | Model | When it runs |
|---|---|---|---|---|
| ticket-writer | Drafts a ticket that someone with no context could pick up: story, follow-up/bug or spike template, insider terms explained, a "Done when" anyone can check, story points. Returns a draft only. | No Edit, Write or NotebookEdit. The tracker's create, edit, comment and transition tools are denied, and so are the chat send and draft tools. | Opus, high effort | When the orchestrator needs a new ticket or a rewrite of a vague one. It creates the ticket only after I approve the draft. |

## Personal agents (all projects)

These live in `~/.claude/agents/` and are used only by the council skill.

| Agent | Role | Tools | Model | When it runs |
|---|---|---|---|---|
| council-member | In "answer" mode, answers a question from an assigned perspective. In "rank" mode, ranks anonymized answers and ends with a FINAL RANKING block. | Read, Grep, Glob, WebSearch, WebFetch (read-only) | Opus, high effort | Only inside a council run |
| council-chair | Writes one final answer from the anonymized answers, the cross-reviews and the average ranking | Read | Opus, high effort | Only at the end of a council run |

## Access rules that apply to all of them

- The reviewers (gap-finder, guardian, verifier) cannot edit code. If they find a problem, they report it, and the lead sends it to the implementer.
- Only the page-integrator publishes, and only TEST pages. The orchestrator publishes the page the operations team uses, after my OK, always to the same URL.
- Production reads are read-only probes, run from a plan I approve first: which code path, how many calls (a hard cap), what gets printed. Real values go only into the report to the orchestrator and the scratchpad, and are deleted afterwards. Timing probes print timings and counts and nothing else.
- No agent downloads a binary from the internet. If a check needs a tool that is not installed, the agent reports "not verified locally" and CI checks it. Agents read external repos as text; they do not clone and run them.
- No agent edits, skips, deletes or marks as expected failure an existing test to make something pass. New tests go in new files.
- In the cmux browser, agents may open, load, navigate, read and take screenshots. They never press buttons that write, approve, reject or apply data.
- A model never approves, rejects or executes a change that the product says needs a human approver.

## Model and effort

All ticket agents run on Opus at high effort. It is set in each file's frontmatter (`model: opus`, `effort: high`), so it does not depend on how the lead launches them. Each lead runs at most two subagents at a time.
