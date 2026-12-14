# cmux agent workflow

Source: author's own, except where [docs/sources.md](docs/sources.md) says otherwise.

How I (Santiago, a developer) run several Claude Code sessions at once inside [cmux](https://github.com/manaflow-ai/cmux): one orchestrator I talk to, one lead per ticket, and subagents that do the actual work. Coworkers asked how the orchestrator, the leads, the delegation, the agents and the skills fit together, so I wrote it down.

The project I use this on is confidential, so I describe it only in generic terms: an MCP server that connects Claude to a company HR and time-tracking system, plus an internal dashboard page that an operations team uses. The agents and skills here are cleaned copies of mine, with the project details taken out.

## The setup in one picture

```
                         Santiago
                            |
                 talks only to the orchestrator
                 (Spanish, short answers, OKs)
                            |
              +-------------v--------------+
              |  Orchestrator              |   cmux workspace "main"
              |  plans, relays, verifies,  |   repo main checkout
              |  publishes only with OK    |
              +----+---------+---------+---+
                   |         |         |      messages between sessions
                   |         |         |      (SendMessage / cmux agent message)
         +---------v--+ +----v-------+ +v-----------+
         | lead-A     | | lead-B     | | lead-C     |   one cmux workspace
         | ticket A   | | ticket B   | | ticket C   |   + one git worktree each
         +-----+------+ +-----+------+ +-----+------+
               |              |              |        Agent tool, max 2 at a time
       +-------+-------+      |       +------+-------+
       |       |       |      |       |              |
   test-   implem-  verifier  ...  gap-finder    guardian
   author  enter
```

- The orchestrator never writes product code. It opens a workspace and a worktree per ticket, writes the lead's brief, brings every lead question to me, checks the leads' claims itself, and does outward-facing actions (push, PR, merge, release, publishing, tickets, chat drafts) only after I say OK.
- A lead never writes code either. It runs the ticket by launching subagents for each step (tests first, then implementation, then verification and review), keeps a decision registry, and sends its open questions up.
- Each subagent does one job, with restricted tools. The three reviewers (gap-finder, verifier, guardian) cannot edit code.

## Why cmux

cmux is a macOS terminal app for running many coding agents side by side. Each workspace is a named entry in a sidebar, with its own panes, status, progress bar and log. What I use it for:

- running many Claude Code sessions, each with its own screen and name;
- giving each ticket its own workspace and worktree, so tickets do not step on each other;
- reading another workspace's terminal with `cmux read-screen`, and messaging the agent in it with `cmux agent message`;
- read-only checks of the dashboard page in the built-in browser;
- checking on leads from my phone;
- closing a finished ticket with one command.

More in [docs/why-cmux.md](docs/why-cmux.md).

## What is in this repo

| Path | What it is |
|---|---|
| [docs/why-cmux.md](docs/why-cmux.md) | What cmux gives this workflow, compared with terminal tabs, tmux, and one long session |
| [docs/orchestrator.md](docs/orchestrator.md) | How the orchestrator works: starting a session, a ticket from plan to close, parallel tickets, memory, handoffs, what it never does |
| [docs/leads.md](docs/leads.md) | A lead's life from brief to done, the registry, questions, overnight mode |
| [docs/agents.md](docs/agents.md) | Every agent: role, tools, model, when it runs |
| [docs/skills.md](docs/skills.md) | Personal skills and the cmux skills |
| [docs/communication.md](docs/communication.md) | How sessions talk to each other, with example messages |
| [docs/a-day-of-work.md](docs/a-day-of-work.md) | A day with three tickets in parallel |
| [docs/rules-of-thumb.md](docs/rules-of-thumb.md) | The working rules as practices |
| [docs/known-issues.md](docs/known-issues.md) | The two cmux bugs that shape recovery, why they happen, and what is still manual |
| [docs/sources.md](docs/sources.md) | Where each piece comes from and what I changed |
| [plugins/cmux-agent-workflow/](plugins/cmux-agent-workflow/) | The Claude Code plugin: agents, the `ticket` command and skill, the council and humanizer skills, the hooks, the templates |
| [examples/skills/](examples/skills/) | Two personal skills (my chat voice, video analysis) as patterns for your own. The plugin does not install them |

## Install the plugin

You need macOS, cmux, Claude Code, `git`, `jq` and, for `ticket close` on squash merges, the GitHub CLI `gh`.

```bash
claude plugin marketplace add foodwebdx/cmux-agent-workflow
claude plugin install cmux-agent-workflow@cmux-agent-workflow
```

Or, inside a session: `/plugin install cmux-agent-workflow --marketplace foodwebdx/cmux-agent-workflow`. Before installing, read [plugins/cmux-agent-workflow/README.md](plugins/cmux-agent-workflow/README.md): the plugin adds hooks that run on every Bash call.

What you get:

- The ticket agents (gap-finder, test-author, implementer, page-integrator, verifier, guardian), the ticket-writer and the council agents.
- A `ticket` command on the Bash PATH, and the `/cmux-agent-workflow:ticket` skill that tells the orchestrator how to use it. `ticket launch` starts each lead as a Claude Code background session, so Claude Code restarts it if it crashes, and shows it in a cmux workspace with a description, phase, progress and log in the sidebar. `ticket watch` reports leads that need you, and `ticket restore` brings leads and their workspaces back after cmux or the Mac restarts.
- Hooks that make Claude Code ask you before a push, a change to a PR, a tag, a release, a chat message, a ticket write or a page publish. Auto mode still shows these prompts.
- Hooks in each lead that keep a heartbeat for `ticket watch` and log every subagent in the sidebar.
- The templates the `ticket` command copies: lead brief, decision registry, shared lead rules, agent rules.

## Try it in 5 minutes

Work in a throwaway repo first. Add `.claude/worktrees/` and `.claude/tickets/` to its `.gitignore`.

1. Open cmux, start Claude Code in the repo's main checkout, and treat that session as the orchestrator. Give it a name you can message later:

   ```bash
   claude -n orchestrator
   ```

2. Prepare a ticket. This creates the worktree and branch from `origin/main`, the decision registry and a brief skeleton:

   ```bash
   ticket start DEMO first-lead "First lead"
   ```

3. Fill in `docs/briefs/lead-DEMO.md`, including its `Summary:` line (the workspace description) and the "Questions" section with the format you want for questions. Then launch the lead. It starts as a background session and opens in its own workspace. It refuses while the brief still has template lines:

   ```bash
   ticket launch DEMO
   ```

4. Watch it without switching to it, and send it a message:

   ```bash
   ticket status
   ticket watch --once
   cmux read-screen --workspace "DEMO First lead" --lines 40
   cmux agent message "DEMO First lead" --from orchestrator "Status in 3 lines, please."
   ```

5. When the lead reports the ticket done, have the orchestrator check the branch (git log, test run) before you look at it. Once it is merged, close it. `ticket close` refuses if the worktree has uncommitted changes, and keeps the branch if it is not merged:

   ```bash
   ticket close DEMO
   ```

Run `cmux --help` on your version before you script anything else. I checked the cmux commands here against cmux 0.65.2.

## License

MIT, see [LICENSE](LICENSE). The humanizer copy in `plugins/cmux-agent-workflow/skills/humanizer/` keeps its own MIT license. The council skill and agents adapt the idea of [karpathy/llm-council](https://github.com/karpathy/llm-council). Everything else is listed in [docs/sources.md](docs/sources.md).
