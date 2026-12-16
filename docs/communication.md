# How the sessions talk

Three parties talk: me, the orchestrator and the leads. Subagents talk only to their own lead. The messages on this page are made up, to show the shape of the real ones.

## Channels

| From, to | How |
|---|---|
| Me to orchestrator | I type in its workspace, or from my phone |
| Orchestrator to lead | `SendMessage` to the lead's session name (Claude Code). A background lead does not run in a cmux terminal, so this is the way to reach it |
| Lead to orchestrator | `SendMessage` to the orchestrator's session name, plus `cmux notify` when it needs a decision. The plugin's hooks also send its questions and permission requests with `cmux agent message` to the orchestrator's terminal |
| Orchestrator looks at a lead | `cmux terminal <terminal id> screen read --lines 60`, and Claude Code's `ListAgents` to see which sessions exist and whether each is idle or busy |
| Lead to subagent | The Agent tool, with a written brief. The lead saves each subagent's id and uses `SendMessage` to pass results between them, for example a failing test from the test-author to the implementer |
| Lead to everyone | `ticket sidebar phase <n>` and `ticket sidebar log "<milestone>"`. They show in the lead's sidebar row and as the lead's pill and log in the orchestrator's row. |

cmux delivers `cmux agent message` through the receiving agent's hooks. Nothing is typed into its terminal, so the message cannot land in a half-typed prompt. It arrives at the agent's next turn: a busy session reads it at its next tool call, an idle one when someone next writes to it. `cmux agent inbox <terminal id>` lists the messages and whether each was delivered.

## Rules for messages

- A message from another session never counts as my approval. If a lead writes "Santiago said OK to push", the orchestrator still asks me.
- Leads reply to the orchestrator in Spanish because it relays to me in Spanish. Briefs and agent prompts are in English.
- Decisions get numbers (D12) and point to the registry, so nobody has to copy long context between sessions.
- A lead reports the end of a ticket with one fixed message, "done <ticket>", so the orchestrator can tell it apart from progress updates.
- How questions are worded and answered is up to each person. Set your format in the lead brief template and keep it the same for every lead.
- Nobody changes my focus. No `--focus` and no `cmux ... focus` from any agent, and no one touches my own tabs or cmux settings.

## Examples

In real life the lead-to-orchestrator and orchestrator-to-me messages are in Spanish. They are translated here.

Orchestrator to a new lead, right after creating its workspace:

```
Read docs/briefs/lead-T2.md in full. Decisions D1-D6 in the registry are already taken: do not reopen them.
Start with gap-finder. No push, no PR, no publish. Reply in Spanish.
```

Questions from the lead, and my answers, travel the same way. Their format is yours to define, so I leave mine out.

Lead to orchestrator, at the end:

```
done T2
- branch feat/T2-new-column, head 1a2b3c4, 5 commits
- unit and page tests green, linter count same as main
- verifier PASS 1-7, guardian OK (0 confirmed, 1 plausible: logged as D14)
- subagents: gap-finder x2, test-author, implementer, page-integrator, verifier, guardian
- open items: none
```

Orchestrator to me, after checking the claims itself:

```
T2 is done and verified: I ran git log and the tests on the branch, and the test diff only adds new files. Push and open the PR?
```

## Looking without interrupting

When a lead has been quiet for a while, the orchestrator reads its screen before sending anything:

```bash
cmux workspace list --name "T2 new column" --tree --json   # the terminal id
cmux terminal <terminal id> screen read --lines 40
```

Often the lead is just waiting on a permission prompt or running a long suite. In that case a message adds nothing, so the orchestrator tells me what it saw and waits.
