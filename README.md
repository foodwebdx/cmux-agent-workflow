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
| [docs/sources.md](docs/sources.md) | Where each piece comes from and what I changed |
| [templates/](templates/) | Lead brief, shared lead rules, decision registry, ticket templates |
| [agents/](agents/) | Cleaned agent definitions you can drop into `.claude/agents/` |
| [skills/](skills/) | Cleaned skill folders you can drop into `~/.claude/skills/` |

## Try it in 5 minutes

You need macOS, cmux and Claude Code. Work in a throwaway repo first.

1. Copy the ticket agents into your repo, and the shared rules file next to them:

   ```bash
   mkdir -p <repo>/.claude/agents
   cp agents/{gap-finder,test-author,implementer,page-integrator,verifier,guardian}.md <repo>/.claude/agents/
   cp agents/shared-rules.md <repo>/.claude/agent-rules.md
   ```

2. Open cmux, start Claude Code in your repo's main checkout, and treat that session as the orchestrator. Give it a name you can message later:

   ```bash
   claude -n orchestrator
   ```

3. Fill in [templates/lead-brief.md](templates/lead-brief.md) for a small ticket and save it as `<repo>/docs/briefs/lead-demo.md`. Create a worktree for it:

   ```bash
   git -C <repo> worktree add .claude/worktrees/demo -b demo/first-lead
   ```

4. Ask the orchestrator to open the lead in its own workspace, or run it yourself:

   ```bash
   cmux workspace create --name "demo ticket" --cwd <repo>/.claude/worktrees/demo --focus false \
     --command "claude -n lead-demo 'Read <repo>/docs/briefs/lead-demo.md in full and start.'"
   ```

5. Watch it without switching to it, and send it a message:

   ```bash
   cmux workspace list
   cmux read-screen --workspace "demo ticket" --lines 40
   cmux agent message "demo ticket" --from orchestrator "Status in 3 lines, please."
   ```

6. When the lead reports the demo ticket done, have the orchestrator check the branch (git log, test run) before you look at it. Then close it:

   ```bash
   cmux workspace close "demo ticket"
   git -C <repo> worktree remove .claude/worktrees/demo
   ```

Run `cmux --help` and `cmux workspace --help` on your version before you script any of this. I checked the cmux commands above against the help output of cmux 0.65.2.

## License

MIT, see [LICENSE](LICENSE). The humanizer copy in `skills/humanizer/` keeps its own MIT license. The council skill and agents adapt the idea of [karpathy/llm-council](https://github.com/karpathy/llm-council). Everything else is listed in [docs/sources.md](docs/sources.md).
