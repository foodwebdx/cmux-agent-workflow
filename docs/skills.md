# Skills

A skill is a folder with a `SKILL.md` that Claude Code loads when the task matches its description, or when I call it by name ([Claude Code docs](https://code.claude.com/docs)). Mine live in `~/.claude/skills/`, so every project gets them. Cleaned copies are in [../skills/](../skills/), and [sources.md](sources.md) says where each one comes from.

## Personal skills

| Skill | What it does | When I use it |
|---|---|---|
| humanizer | Rewrites text that reads like a model wrote it: not-X-but-Y contrasts, one-line closers, forced triads, dashes everywhere, inflated words, bold labels on every bullet. Keeps every fact. It has a file mode (rewrite a file in place, prose only) and an embedded mode (return only the final text inside another task). | On every document a human will read: PR descriptions, decision write-ups, guides for the operations team, this repo. Leads run it on their final human doc. It is [blader/humanizer](https://github.com/blader/humanizer) (MIT), copied here with its license. |
| santi-voice | Drafts chat messages the way I write them: Colombian Spanish with voseo, a little Cali slang, short, warm, and never an em dash. | Every chat draft the orchestrator writes for me. It creates the draft in the chat tool, and I send it myself. |
| council | Runs a small "council" of Opus subagents on one hard question. I adapted the idea from [karpathy/llm-council](https://github.com/karpathy/llm-council). Each member answers from a different perspective (security, operations, the end user, simplicity, devil's advocate), then every member ranks the anonymized answers, and a chair writes one final answer with the remaining disagreements. | Only when I say "council" or "consejo". A run launches about 11 Opus agents, so a lead may use it at most once per ticket, and only for a design choice with real trade-offs. |
| video-insights | Wraps the `/watch` skill of the [claude-video](https://github.com/bradautomates/claude-video) plugin, which pulls frames and a transcript from a video on my machine. It builds a timeline of beats from both, marks what is inferred and what the frame sampling could have missed, and then answers questions or proposes a new skill or agent based on the video. | When I share a tutorial or a demo recording and want answers with timestamps, or want to turn the process in the video into a skill. |

## cmux skills

The cmux team publishes skills that teach an agent to use the cmux CLI without getting in the user's way ([manaflow-ai/cmux-skills](https://github.com/manaflow-ai/cmux-skills)). I have these five installed. They are not copied into this repo.

| Skill | What it covers |
|---|---|
| cmux-workspace | Acting inside the caller's own workspace: helper panes on the right, sidebar status, progress and log, and the rule to never change my focus unless I ask |
| cmux-cli | The CLI as a whole: discovery with `cmux --help`, workspaces, panes, surfaces, `read-screen`, `send`, notifications, settings. Written for cmux 0.x; on cmux 2, `cmux skill show` prints the current agent guide |
| cmux-browser | The built-in browser: open, navigate, snapshot, screenshot, cookies, console. My verifiers use it read-only. |
| cmux-artifact | Evidence pages: collect real command output, screenshots and timings into a durable HTML page and open it in a helper pane |
| cmux-ref | Reading pasted workspace, pane and surface refs so the agent targets exactly that one |

Leads and verifiers get these through the brief ("the cmux-workspace, cmux-cli and cmux-artifact skills are available").

## Skills from Claude Code itself

Two built-in skills show up in my agent definitions:

- code-review, which the guardian runs at high effort on the branch diff;
- security-review, which the guardian also runs on the diff.

## Company skills

My company has its own internal skill kit for data engineering, which is not part of this repo.

## Writing your own

What has worked for me:

- Write skills and agent prompts in English, even if you talk to Claude in another language. I talk to the orchestrator in Spanish, but every brief, skill and agent is in English.
- Put the trigger in the description, and say when not to use it. The council skill says "use ONLY when the user explicitly asks", because each run costs about 11 Opus agents.
- If a skill depends on a fixed prompt, paste the prompt verbatim into the skill. video-insights carries its ingestion prompt word for word, so every run gives the same kind of timeline.
