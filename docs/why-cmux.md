# Why cmux

[cmux](https://cmux.com) is an open source macOS terminal built on Ghostty, with vertical tabs and notifications for AI coding agents. The code is at [manaflow-ai/cmux](https://github.com/manaflow-ai/cmux), and I run version 2.0.0 (the plugin needs 2.0 or later; plugin 0.4.x was the last for cmux 0.x). On a normal day I have two or three tickets running in parallel, each with its own Claude Code lead, plus the orchestrator I talk to. I need to see all of them at once, message them, and close them when they finish.

## What I use and why

| cmux feature | What I do with it |
|---|---|
| Workspaces in a sidebar, each with a name | One workspace per ticket ("perf dashboard", "new column", "meeting prep") and one for the orchestrator. I can see at a glance which ones exist. |
| Sidebar status, progress and log per workspace | Leads run `ticket sidebar`, which calls `cmux workspace <id> status set`, `progress set` and `log append`, so the sidebar shows "2 tests" and a progress bar without me opening the workspace. |
| `cmux workspace create --cwd ... --json` | The orchestrator opens a lead in a fresh workspace, in the ticket's git worktree, and attaches it to the lead. cmux does not move my focus to it, so my screen does not jump. |
| `cmux terminal <id> screen read` | The orchestrator reads a lead's terminal to see if it is stuck on a permission prompt or still running a test suite, without typing into it. |
| `cmux agent message <terminal id> --from <name> -- "<text>"` | Sends a message to the agent in another terminal. cmux delivers it through the agent's hooks instead of typing into the terminal, so it cannot land in a half-typed prompt. The agent reads it at its next turn; an idle one reads it when someone next writes to it. |
| `cmux notify` | A lead raises a desktop notification when it needs a decision. |
| Built-in browser (`cmux browser open`, `snapshot`, `screenshot`) | The verifier opens the dashboard page in a helper pane, loads it and takes screenshots for its evidence. It only reads; it never clicks a button that writes data. |
| `cmux workspace <id> close` | When a ticket is done and I say OK, the orchestrator closes the workspace and removes the worktree. |
| Phone access | I check on leads from my iPhone through a third-party community app. It talks to a small relay on my Mac that listens only on my private Tailscale network, with socket password auth turned on in cmux and auto-update turned off. The Mac has to be awake for it to work. |

## Compared with the alternatives

### Terminal tabs or tmux

Tabs or tmux can run several Claude Code sessions too, and tmux can capture another pane's text. What cmux adds for this workflow:

- A message channel into a running agent. With tmux you type into its pane with `send-keys`, and the text gets mixed into whatever the agent is doing at that moment. `cmux agent message` goes through hooks and sits in a queue until the agent's next turn.
- Status, a progress bar and a log per workspace in the sidebar, so I do not open each tab to know what it is doing.
- A browser pane inside the same workspace as the lead that is checking the page.
- New workspaces that do not take my focus, and cmux skills that tell agents never to call the focus-changing commands unless I ask, so my screen stays where I left it.

cmux also has tmux compatibility commands, such as `capture-pane`, `wait-for` and `swap-pane`.

### One long Claude Code session doing everything

What I get from splitting the work across sessions:

- Each lead's context holds one ticket. The orchestrator's context holds summaries and decisions, which is what I talk to it about.
- Each ticket has its own worktree, so two tickets never edit the same checkout or share a test run.
- I can leave two or three tickets running overnight and read one summary per ticket in the morning.
- If one lead goes off track, I close that workspace. The other tickets and the orchestrator keep their state.

## What cmux does not do for me

- It does not decide who may approve what. That lives in the agent definitions, the briefs and my rules (see [rules-of-thumb.md](rules-of-thumb.md)).
- It does not create the git worktrees. The orchestrator runs `git worktree add` before it opens the workspace.
- The cross-session messaging I use most (Claude Code's `SendMessage` to a session name, and `ListAgents` to see which sessions are idle or busy) is a Claude Code feature. cmux adds its own `cmux agent message` and `cmux agent inbox`. I use both.
