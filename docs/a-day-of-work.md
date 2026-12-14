# A day of work

This is a typical day for me, with the details made generic. Three tickets run in parallel:

- T1: make the dashboard page load faster;
- T2: add a new column to the dashboard, visible only to people with an extra read role;
- T3: prepare a meeting with the operations team, plus chat drafts for it. No code.

The project is the MCP server for the company's HR and time-tracking system, plus the operations team's dashboard page.

## The night before, around 23:00

T1 has a brief that says: make the two slowest actions on the page much faster, or prove where the floor is. Time every test and both flows before and after with a benchmark script the lead writes. Do not touch any existing test. Behaviour and security stay the same.

Before going to sleep I tell the orchestrator: "no questions tonight for T1, log them for tomorrow". It forwards that to lead-T1. From then on, lead-T1 takes the most conservative option at every fork and writes each one under "questions for tomorrow" in its registry.

T2 is waiting on one decision from me, so it is idle. T3 is idle too.

## Overnight

lead-T1 works through its phases: a general-purpose subagent profiles where the time goes, gap-finder lists what the benchmark needs, the implementer makes small commits, the verifier and guardian check the result. Two subagents at a time at most. Around 05:00 it sends "done T1" with the branch head, the benchmark summary and its argument for why it could not go faster.

Before I wake up, the orchestrator runs the benchmark script itself on main and on the branch, and compares its numbers with the lead's.

## Morning, 08:30

I open cmux. The sidebar shows T1 done, T2 idle on a question, T3 idle. I ask the orchestrator for a status. I get five lines in Spanish:

- T1 done: a few times faster, not the target; the floor is the external system's own latency. The orchestrator's own benchmark run matches the lead's within a couple of percent. Six questions for me in the registry.
- T2 waiting on D9 (who sees the new column).
- T3 idle, ready to start.
- Nothing pushed, nothing published.
- Two chat threads where someone may have answered overnight.

I answer the six T1 questions. On one of them I turn down the option the lead preferred, because it would make one flow slightly slower than main, and I do not accept anything slower than main. The orchestrator passes the answers to lead-T1, and to lead-T2 it passes my answer on D9.

## Late morning

lead-T1 starts a follow-up with my answers in the same workspace and worktree. lead-T2 restarts: test-author writes the tests for the new column with synthetic data, the implementer follows.

I ask the orchestrator to start T3. It writes a brief and opens a new workspace. lead-T3 has no code to write. It runs gap-finder over the open points, has a general-purpose subagent draft the agenda, and has the guardian check the agenda for names and sensitive data before anything leaves.

## Meeting at 13:00

I am in a meeting about something else. I ask the orchestrator short questions ("T2 status?"), and it answers in two or three lines. When lead-T3 asks who the meeting invitation should go to, the orchestrator holds the question until I am out of the meeting.

## Afternoon

T1's follow-up is done. The orchestrator runs the benchmark again and shows me the before and after for each flow, in seconds. I say OK to push and open the PR. It pushes, opens the PR without any AI attribution in the body, and waits for CI. When CI is green I say OK to merge. Merging deploys, so that is a separate OK. After the release the orchestrator checks the server's reported version to confirm what is live.

lead-T3 reports T3 done: agenda file, two chat drafts. The orchestrator shows me the exact text of each draft. I change one word, and it updates the draft. I send both myself from the chat app.

## Evening

lead-T2 reports T2 done. The orchestrator verifies it, and with my OK at each step it pushes, opens the PR and merges after CI. It publishes the new page to a TEST copy, I check it in the browser, and after another OK it publishes the page the operations team uses. The ticket stays open until the operations team confirms it does what they asked, because for me merged and deployed is not Done.

## Closing

Before I leave:

- the orchestrator updates its memory files with what changed today (what is live, what waits on whom);
- with my OK it closes the T1 and T3 workspaces and removes their worktrees;
- T2's workspace stays open until the operations team signs off, in case they ask for changes;
- I ask it to remind me which `docs/` files I still need to commit myself.

If something should run overnight, it gets a brief now, with "no questions tonight" in it.
