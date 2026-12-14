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
| [humanizer](../plugins/cmux-agent-workflow/skills/humanizer/) | Rewrites text to remove the usual signs of AI writing | https://github.com/blader/humanizer (MIT, Siqi Chen). Its patterns come from Wikipedia's "Signs of AI writing" (https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing), and the SKILL.md cites a research paper (arXiv 2606.04177). | Copied as installed on my machine, with its MIT license next to it. I only added a "Source:" line. |
| [council](../plugins/cmux-agent-workflow/skills/council/) | Runs a council of Opus subagents on one hard question: independent answers, anonymous cross-ranking, one synthesis | Author's own adaptation of Andrej Karpathy's llm-council idea (https://github.com/karpathy/llm-council) | Nothing besides the "Source:" line. It had no project details. |
| [santi-voice](../examples/skills/santi-voice/) | Drafts chat messages in my Colombian Spanish voice | Author's own | Instructions translated to English; people's names in the examples replaced with `<name>`; one example made generic |
| [video-insights](../examples/skills/video-insights/) | Analyzes a video with a fixed ingestion prompt and turns it into answers, a skill or an agent | Author's own. It wraps the `watch` skill of the claude-video plugin (https://github.com/bradautomates/claude-video, MIT). | Company and project names, my machine's paths and my local setup replaced with generic text |
| cmux-cli, cmux-browser, cmux-workspace, cmux-ref, cmux-artifact | Skills that teach an agent to use the cmux CLI and browser without disturbing the user | https://github.com/manaflow-ai/cmux-skills, installed from commit 34027c77, reviewed 2026-11-23 | Not copied. Install them from their repo. |
| code-review, security-review | Review skills the guardian agent runs | Built into Claude Code | Not copied |

## Agents

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [gap-finder, test-author, implementer, page-integrator, verifier, guardian](../plugins/cmux-agent-workflow/agents/) | The subagents a lead launches for each step of a ticket | Author's own, written for a private project | Project names, file names, URLs, ticket keys and product rules replaced with generic placeholders. I added two rules that lived only in briefs and memory files (tests are untouchable, no binaries from the internet) to the shared rules. |
| [agent-rules.md](../plugins/cmux-agent-workflow/templates/agent-rules.md) | The rules every ticket agent reads first | Author's own | Same cleaning as above |
| [ticket-writer](../plugins/cmux-agent-workflow/agents/ticket-writer.md) | Drafts tickets for readers with no context | Author's own | Tracker project, custom field ids, fix versions and tool names replaced with placeholders; product examples made generic |
| [council-member, council-chair](../plugins/cmux-agent-workflow/agents/) | The members and the chair of a council run | Author's own adaptation of llm-council (https://github.com/karpathy/llm-council) | Nothing besides the "Source:" line |
| general-purpose | Claude Code's built-in subagent | Built into Claude Code | Not copied |

## Plugin

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [plugin.json and marketplace.json](../plugins/cmux-agent-workflow/.claude-plugin/plugin.json) | Package the repo as a Claude Code plugin and a one-plugin marketplace | Author's own. Formats from the Claude Code plugin docs: https://code.claude.com/docs/en/plugins/manifest-reference and https://code.claude.com/docs/en/plugin-marketplaces | Not applicable |
| [ticket](../plugins/cmux-agent-workflow/bin/ticket) | Command that starts, launches, lists and closes a ticket's worktree and workspace | Author's own. It scripts the steps my orchestrator used to run by hand | Not applicable |
| [lead-sidebar.sh](../plugins/cmux-agent-workflow/hooks/scripts/lead-sidebar.sh) | Heartbeat and sidebar log for leads | Author's own. Hook events from https://code.claude.com/docs/en/hooks; background sessions (`claude --bg`, `claude agents --json`, `claude attach`) from the Claude Code CLI help, checked on version 2.1.346 | Not applicable |
| `ticket restore` | Brings leads and their workspaces back after a restart | Author's own. The record-then-resume idea comes from a demo of the Rex terminal by reemus_dev, https://www.youtube.com/watch?v=zZYWQRE-0xs (12:12 to 13:13). cmux resume bindings from `cmux surface resume --help` and https://cmux.com/docs/session-restore | Not applicable |
| `ticket watch` | Watchdog that only reports | Author's own. Ideas taken, not code: a failure-mode table from public watchdogs for coding agents such as https://github.com/asheshgoplani/agent-deck and https://github.com/palios-taey/claude-code-api-watchdog, and cmux's session restore (https://cmux.com/docs/session-restore) | Not applicable |
| [ask-before-outward.sh](../plugins/cmux-agent-workflow/hooks/scripts/ask-before-outward.sh) and [hooks.json](../plugins/cmux-agent-workflow/hooks/hooks.json) | PreToolUse hook that makes Claude Code ask before outward actions | Author's own. The `ask` decision and matcher rules are from https://code.claude.com/docs/en/hooks | Not applicable |

## Templates and docs

| Item | What it is | Where it comes from | What I changed |
|---|---|---|---|
| [templates/lead-brief.md](../plugins/cmux-agent-workflow/templates/lead-brief.md), [templates/shared-lead-rules.md](../plugins/cmux-agent-workflow/templates/shared-lead-rules.md) | Brief and common rules for a lead | Author's own: built from three real lead briefs and the shared lead rules of a private project | Everything project-specific removed; the structure and rules kept |
| [templates/decision-registry.md](../plugins/cmux-agent-workflow/templates/decision-registry.md) | Per-ticket decision log | Author's own, from the registries the leads keep | Written as a blank template |
| [templates/tickets.md](../plugins/cmux-agent-workflow/templates/tickets.md) | Story, follow-up/bug and spike templates, story-point scale | Author's own, taken from the ticket-writer agent | Project names and examples made generic |
| [docs/](./) | How the workflow runs | Author's own, from my orchestrator handoff notes and my saved working rules | Written for this repo; every project fact removed |
