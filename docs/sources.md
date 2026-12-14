# Sources

Where each piece of this repo comes from and what I changed. "Author's own" means I wrote it, with Claude Code's help, for my own use or for a private work project.

## Tools

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| cmux | A Ghostty-based macOS terminal with vertical tabs and notifications for AI coding agents. I run cmux 0.65.2. | https://cmux.com, open source at https://github.com/manaflow-ai/cmux | Nothing. I checked the command examples in the docs against `cmux --help` on 0.65.2. |
| Claude Code | The agent that runs in every workspace: subagents, skills, plugins, memory, cross-session messaging | https://code.claude.com/docs | Nothing |
| Claude Code plugins | Where plugins come from | Official marketplace: https://github.com/anthropics/claude-plugins-official | Nothing |
| Phone access | A third-party community iPhone app with a relay on the Mac, reachable only over my private Tailscale network | Not linked here | Described only. No setup files in this repo. |

## Skills

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [humanizer](../skills/humanizer/) | Rewrites text to remove the usual signs of AI writing | https://github.com/blader/humanizer (MIT, Siqi Chen). Its patterns come from Wikipedia's "Signs of AI writing" (https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing), and the SKILL.md cites a research paper (arXiv 2606.04177). | Copied as installed on my machine, with its MIT license next to it. I only added a "Source:" line. |
| [council](../skills/council/) | Runs a council of Opus subagents on one hard question: independent answers, anonymous cross-ranking, one synthesis | Author's own adaptation of Andrej Karpathy's llm-council idea (https://github.com/karpathy/llm-council) | Nothing besides the "Source:" line. It had no project details. |
| [santi-voice](../skills/santi-voice/) | Drafts chat messages in my Colombian Spanish voice | Author's own | Instructions translated to English; people's names in the examples replaced with `<name>`; one example made generic |
| [video-insights](../skills/video-insights/) | Analyzes a video with a fixed ingestion prompt and turns it into answers, a skill or an agent | Author's own. It wraps the `watch` skill of the claude-video plugin (https://github.com/bradautomates/claude-video, MIT). | Company and project names, my machine's paths and my local setup replaced with generic text |
| cmux-cli, cmux-browser, cmux-workspace, cmux-ref, cmux-artifact | Skills that teach an agent to use the cmux CLI and browser without disturbing the user | https://github.com/manaflow-ai/cmux-skills, installed from commit 34027c77, reviewed 2026-11-23 | Not copied. Install them from their repo. |
| code-review, security-review | Review skills the guardian agent runs | Built into Claude Code | Not copied |

## Agents

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [gap-finder, test-author, implementer, page-integrator, verifier, guardian](../agents/) | The subagents a lead launches for each step of a ticket | Author's own, written for a private project | Project names, file names, URLs, ticket keys and product rules replaced with generic placeholders. I added two rules that lived only in briefs and memory files (tests are untouchable, no binaries from the internet) to the shared rules. |
| [shared-rules.md](../agents/shared-rules.md) | The rules every ticket agent reads first | Author's own | Same cleaning as above |
| [ticket-writer](../agents/ticket-writer.md) | Drafts tickets for readers with no context | Author's own | Tracker project, custom field ids, fix versions and tool names replaced with placeholders; product examples made generic |
| [council-member, council-chair](../agents/) | The members and the chair of a council run | Author's own adaptation of llm-council (https://github.com/karpathy/llm-council) | Nothing besides the "Source:" line |
| general-purpose | Claude Code's built-in subagent | Built into Claude Code | Not copied |

## Templates and docs

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [templates/lead-brief.md](../templates/lead-brief.md), [templates/shared-lead-rules.md](../templates/shared-lead-rules.md) | Brief and common rules for a lead | Author's own: built from three real lead briefs and the shared lead rules of a private project | Everything project-specific removed; the structure and rules kept |
| [templates/decision-registry.md](../templates/decision-registry.md) | Per-ticket decision log | Author's own, from the registries the leads keep | Written as a blank template |
| [templates/tickets.md](../templates/tickets.md) | Story, follow-up/bug and spike templates, story-point scale | Author's own, taken from the ticket-writer agent | Project names and examples made generic |
| [docs/](./) | How the workflow runs | Author's own, from my orchestrator handoff notes and my saved working rules | Written for this repo; every project fact removed |
