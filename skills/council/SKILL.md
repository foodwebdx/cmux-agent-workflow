---
name: council
description: "Convenes a council of Opus subagents, in the style of karpathy/llm-council: each member answers independently from a different perspective, then every member ranks the anonymized answers, and a chair synthesizes a final answer. Use ONLY when the user explicitly asks for it with 'council', 'consejo' or /council. Each run launches about 11 Opus agents: never trigger it on your own initiative."
---

Source: author's own adaptation of the llm-council idea by Andrej Karpathy (https://github.com/karpathy/llm-council). See docs/sources.md.

# Council

An adaptation of https://github.com/karpathy/llm-council for Claude Code. llm-council gets diversity from several model
providers; here it comes from **different perspectives**, and every member runs on Opus. This skill runs in the main
thread, which is the only one that can launch subagents. Members use the `council-member` agent; the synthesis is done
by `council-chair`.

**Cost:** with 5 members that is 5 answers, 5 rankings and 1 synthesis, about 11 Opus agents. Before starting,
confirm the question, the perspectives and the number of members with the user if they did not give them.

## Setup

1. **Neutral question.** Write it to `<scratchpad>/council/question.md` with:
   - the context and verified facts (with sources);
   - the options;
   - what is being asked;
   - the answer format.

   **Do not include a prior recommendation.** If some documents already take a position, tell members not to read
   them. Members are read-only: if they need code from a branch that is not in the working tree, extract it yourself
   first (for example with `git show`) and put it in the scratchpad.
2. **Perspectives.** Pick 3 to 5, distinct from each other. Examples: security, operations/SRE during an incident,
   the person who uses the system, simplicity and maintenance, and a devil's advocate who challenges the obvious
   option. The devil's advocate adds a lot.

## Stage 1: independent answers

- Launch one `council-member` per perspective, **at most 2 in parallel**. When you launch it:
  - give it the path to the question and its perspective;
  - set the mode to "answer";
  - tell it not to name its perspective in the text, because the answers get anonymized later.
- The member returns its answer in its final message. Save it to `<scratchpad>/council/stage1-<perspective>.md`.
- Each answer ends with a `RECOMMENDATION: ...` line and the conditions that make it safe.

## Stage 2: anonymous cross-review

1. **Shuffle the order** of the answers and label them "Response A", "Response B", and so on. Keep the
   label → perspective map to yourself. Write the labeled answers to `<scratchpad>/council/anonymized.md`, with no
   author and no file names.
2. Launch one `council-member` per member in "rank" mode, also at most 2 at a time. Each one:
   - reads the question and `anonymized.md`;
   - evaluates each answer (what it does well and what it misses);
   - ends with this exact block:

```
FINAL RANKING:
1. Response X
2. Response Y
...
```

   As in llm-council, each member ranks every answer, including its own, without knowing which one it is.
3. **Aggregate.** For each answer, find its position in every `FINAL RANKING:` block and average them (lower is
   better). Do the math yourself, no script. If a ranking lacks the block, look for the labels in order; if they are
   missing too, discard that ranking and note it.

## Stage 3: chair

Launch one `council-chair`. Give it:
- the path to the question;
- the stage 1 answers, in `anonymized.md`;
- the stage 2 texts (`<scratchpad>/council/stage2-<n>.md`);
- the aggregate ranking table.

Do not tell it which perspective wrote each answer. It returns a single final answer, with agreements, disagreements
and conditions.

## Delivery to the user

- The final recommendation in a few lines.
- A table: label, perspective (revealed only now), each member's recommendation and average rank.
- Disagreements that remain open and the decision each one implies.
- Paths to the scratchpad files. If the user asks for a document, give it sections for:
  - the problem;
  - the options;
  - a summary of each member;
  - the ranking;
  - the synthesis;
  - the recommendation.

## Rules

- At most 2 subagents at a time.
- Members and the chair are read-only. None of them writes to the repo, commits, pushes, or posts to Slack, Jira or
  GitHub.
- Anonymity: neither stage 2 nor stage 3 reveals which perspective wrote each answer.
- Do not use the names of people from the user's work in texts that go to repos or tickets; use roles.
