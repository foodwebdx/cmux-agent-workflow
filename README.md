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
- reading another workspace's terminal with `cmux terminal <id> screen read`, and messaging the agent in it with `cmux agent message`;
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
| [tests/](tests/) | Tests for the hooks and the `ticket` command. CI runs them on every pull request |
| [examples/skills/](examples/skills/) | Two personal skills (my chat voice, video analysis) as patterns for your own. The plugin does not install them |

## Install the plugin

You need macOS, cmux 2.0 or later, Claude Code, `git`, `jq` and, for `ticket close` on squash merges, the GitHub CLI `gh`.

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

With cmux 0.x, stay on plugin 0.4.x: cmux 2 replaced the CLI, and `ticket` stops with a message when it finds a cmux older than 2.0.

### Sidebar rows in cmux 2

A cmux 2 sidebar row shows only the icon, the name and a progress bar by default. To see the leads' pills, the last log line, the branch, the folder and the PR on each row, as in cmux 0.x, turn on these settings (the plugin does not change your cmux settings):

```bash
cmux settings set sidebar.workspaceRow.agentStatus true   # the lead pills and the agents' status, one line each
cmux settings set sidebar.workspaceRow.log true           # the newest log line
cmux settings set sidebar.workspaceRow.branch true
cmux settings set sidebar.workspaceRow.directory true
cmux settings set sidebar.workspaceRow.pullRequest true
```

The same items also exist per kind of row (`sidebar.workspaceRow.agent.*`, `terminal.*`, `browser.*`, `mixed.*`), so check them if a row ignores the general setting. `sidebar.workspaceRow.lines` sets the whole layout instead, up to 3 lines of 6 items.

## The `ticket` command

`ticket` runs a ticket's lifecycle. The orchestrator runs it; leads only use `ticket sidebar`. The owner runs none of it.

### One ticket, in order

| Command | When | What it does |
|---|---|---|
| `ticket start <KEY> <slug> "<title>"` | Opening a ticket | Creates branch `feat/<KEY>-<slug>` from `origin/main` and its worktree in `.claude/worktrees/<KEY>`, the decision registry `docs/decisions/<KEY>.md` and a brief skeleton `docs/briefs/lead-<KEY>.md`. If the repo already has its own agent rules file (`.claude/*rules*.md`), it does not add the generic one. |
| (the orchestrator fills in the brief) | Between start and launch | Including the `Summary:` line, which becomes the workspace description in the sidebar. |
| `ticket launch <KEY>` | Starting the lead | Checks that the brief is filled in and that no lead runs for the ticket yet. Opens a workspace for the lead in the collapsed leads group, starts `lead-<KEY>` as a background session (`claude --bg`) with that workspace's terminal as its cmux identity, shows it in the workspace's terminal with `ticket attach <KEY>` (the real `claude attach`, never cmux's claude wrapper), saves its session id, adds its pill to the orchestrator's sidebar row (coloured by the lead's state, and tied to the lead's process so it goes if the lead dies), and starts the watchdog if it is not running. |
| `ticket sidebar phase\|log` | Used by the lead at every phase | `phase 1` to `6` and `phase done` set a standard phase name with a fixed progress: 1 gap-finder 10%, 2 tests 25%, 3 implementer 40%, 4 page 60% (only with a page-integrator), 5 verifier 75%, 6 guardian 90%, done 100%. `log` adds a milestone. Both update the lead's sidebar and its pill and log lines in the orchestrator's row. `status` and `progress` still take free text. |
| `ticket close <KEY>` | When the owner confirms the ticket is done | Closes the workspace, stops and removes the background session (its conversation is kept), removes the worktree, deletes the branch once it is merged, and clears the pill. It refuses with uncommitted changes and never deletes an unmerged branch. |

### Watching

| Command | What it does |
|---|---|
| `ticket status` | One line per open ticket: branch, commits ahead, clean or dirty, lead condition, workspace. A workspace whose terminal runs some other Claude session is marked "stray session in workspace". A last line shows the watchdog's pid and plugin version, and flags a watchdog still on an older version. |
| `ticket attach <KEY>` | Shows a lead in the current terminal: waits for `lead-<KEY>`, then runs the real `claude attach`. In a cmux 2 terminal, a plain `claude attach` goes through cmux's wrapper and opens a new, empty session instead. |
| `ticket watch` | The watchdog, in its own workspace. Every 60 seconds it checks for a lead that waits on a permission, is idle, failed, hit a rate limit, is gone, loops, or has been busy with no activity for 15 minutes. It alerts once per change: at once on the orchestrator's row and as a notification, and as a `cmux agent message` that the orchestrator reads at its next turn. A silent lead first gets a nudge from the orchestrator; if it stays silent, the watchdog stops and resumes it in the same session, at most twice an hour. A loop is only reported. It saves the plugin version it runs: after a plugin update, the next `ticket launch` or `ticket restore` stops a watchdog left on the old version and starts the new one in the same terminal. |

### Lead questions and permissions

| Command | What it does |
|---|---|
| `ticket pending` | Lists permission requests waiting for the owner: lead, request id, tool, command. |
| `ticket approve <KEY> <id> yes\|no` | Passes the owner's answer to the lead. The orchestrator runs it only with the owner's answer for that request, one at a time, and a "yes" also makes Claude Code ask the owner to confirm. A request with no answer is denied after 10 minutes. |

### After a restart

| Command | What it does |
|---|---|
| `ticket restore` | Run by the orchestrator when it starts, after reading the handoff. For each ticket it resumes the lead in its own session if it is not running, and reopens its workspace if it is missing or shows a plain shell. It also redraws the pills from the saved state, puts the workspaces back in the group, collapses it, and starts the watchdog if needed. It leaves alone whatever is already running. [docs/known-issues.md](docs/known-issues.md) explains why this is needed. |

### What happens without any command

The plugin's hooks, inside each lead:

- an `AskUserQuestion` from the lead reaches the orchestrator instead of waiting on the lead's screen;
- a permission request from the lead reaches the orchestrator right away and waits for the owner's answer, and cmux marks the lead's tab as needing the owner until it is answered;
- each subagent's start and finish goes to the log;
- a heartbeat for the watchdog is written, and a loop is marked when there is one;
- any push, PR change, tag, release, GitHub comment, chat message, ticket write or page publish stops at a Claude Code prompt.

### A typical day

`start`, the orchestrator fills in the brief, `launch`. The lead works and updates its sidebar, and the owner follows everything from the orchestrator's row. Questions reach the owner through the orchestrator. When the lead is done, the orchestrator checks its work, ships it with the owner's OK and, once the owner confirms, runs `close`. If cmux restarts, the owner opens the orchestrator and it runs `restore`.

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
   cmux workspace list --name "DEMO First lead" --tree --json   # its terminal id
   cmux terminal <terminal id> screen read --lines 40
   ```

   To message the lead, ask the orchestrator to send `SendMessage` to `lead-DEMO`, for example "Status in 3 lines, please."

5. When the lead reports the ticket done, have the orchestrator check the branch (git log, test run) before you look at it. Once it is merged, close it. `ticket close` refuses if the worktree has uncommitted changes, and keeps the branch if it is not merged:

   ```bash
   ticket close DEMO
   ```

Run `cmux --help` on your version before you script anything else. I checked the cmux commands here against cmux 2.0.0.

## Running the tests

```bash
bash tests/run.sh            # every test file
bash tests/run.sh ticket     # only the files whose name contains "ticket"
```

The tests need bash, git and jq. `cmux`, `claude` and `gh` are replaced by stubs that log their calls, and each test works in a throwaway repo in a temporary folder, so a run never touches your cmux, your Claude sessions or GitHub. GitHub Actions runs the same command on Ubuntu and macOS for every pull request and every push to main ([.github/workflows/tests.yml](.github/workflows/tests.yml)).

| File | What it covers |
|---|---|
| [tests/test-outward-hook.sh](tests/test-outward-hook.sh) | Which commands and MCP tools make Claude Code ask, and which pass |
| [tests/test-lead-hooks.sh](tests/test-lead-hooks.sh) | The lead hooks: only the lead's own session counts, questions and permission requests reach the orchestrator, the heartbeat, subagent log lines and the loop detector |
| [tests/test-ticket.sh](tests/test-ticket.sh) | Every `ticket` subcommand, with its refusals, the watchdog conditions and the restore paths |
| [tests/test-manifests.sh](tests/test-manifests.sh) | The JSON manifests parse and agree, hooks point at scripts that exist, and every script passes `bash -n` |

Before a release, also run `claude plugin validate plugins/cmux-agent-workflow` and `claude plugin validate .`. CI skips them because they would need Claude Code installed on the runner.

## License

MIT, see [LICENSE](LICENSE). The humanizer copy in `plugins/cmux-agent-workflow/skills/humanizer/` keeps its own MIT license. The council skill and agents adapt the idea of [karpathy/llm-council](https://github.com/karpathy/llm-council). Everything else is listed in [docs/sources.md](docs/sources.md).
