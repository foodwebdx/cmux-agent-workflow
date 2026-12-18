# The orchestrator

The orchestrator is the one Claude Code session I talk to during the day. It runs in its own cmux workspace on the repo's main checkout. It plans tickets with me, opens a lead for each one, carries questions and answers between the leads and me, checks what the leads say they did, and runs every step that leaves my machine once I approve it. It never writes product code.

I keep it as a single session for three reasons. I read one chat instead of five. It holds the state of every ticket at once, so it notices when two tickets touch the same file or when one has to merge before another. And every outward action (push, merge, release, publish, ticket, chat draft) passes through one place where I can say yes or no.

## Where it runs and what it uses

It runs on the main checkout, never inside a worktree. That checkout holds what has to outlive a ticket: the briefs in `docs/briefs/`, the decision registries in `docs/`, and the handoff files. Leads run in worktrees under `.claude/worktrees/<ticket>`, and those are deleted when the ticket closes.

| Tool | What the orchestrator uses it for |
|---|---|
| `git`, `gh` | Worktrees and branches, checking commits and diffs, PRs, CI status, tags, releases |
| `cmux` CLI | Creating and closing workspaces, reading a lead's screen, messages, sidebar status |
| `SendMessage`, `ListAgents` (Claude Code) | Messaging a lead by session name, seeing which sessions exist and whether each is idle |
| Agent tool | Its own one-off helpers: a ticket draft from the ticket-writer agent, a read-only probe, a second opinion |
| Connectors | Issue tracker, chat, shared docs. It reads freely; it writes only drafts, or with my OK |
| A memory folder | One small file per rule or fact, plus an index it loads at the start of every session |

## Starting a session

A new orchestrator session does this before anything else:

1. Reads the latest handoff file in full, then the memory index.
2. Runs `ticket restore`. After cmux or the Mac restarts, it resumes every lead that is not running from the session id saved at launch, and reopens every lead workspace that is missing or shows a plain shell. Leads that are running are left alone.
3. Lists what is alive with `cmux workspace list --tree` and `ListAgents`, and reads the last lines of each lead's screen with `cmux terminal <terminal id> screen read --lines 40`.
4. Compares that with the handoff. A lead the handoff calls busy that is now idle, or a workspace the handoff does not mention, goes to the top of the status.
5. Gives me a short status, including what `ticket restore` did, and waits. After a restart it does not pick work back up by itself, because I may have decided things after the handoff was written.

## One ticket from start to finish

### 1. Plan

I name the tickets I want to move. For each one the orchestrator reads the ticket, any related registry and the code it will touch, then proposes an order. It looks for tickets that edit the same files (those run one after the other, or the second branch starts from the first), tickets that wait on someone outside the team (those stay parked with a note of who and for what), and tickets too big for one PR (it proposes a split). I decide the order.

### 2. Prepare

```bash
ticket start <ticket> <slug> "<short title>"
```

The plugin's `ticket` command fetches `origin/main` and creates the worktree `.claude/worktrees/<ticket>` on a new branch `feat/<ticket>-<slug>`. It also copies two templates into `docs/`: the decision registry and a brief skeleton. By hand, the worktree part is:

```bash
git -C <repo> fetch origin
git -C <repo> worktree add .claude/worktrees/<ticket> -b feat/<ticket>-<slug> origin/main
```

Then the orchestrator adds to the registry every decision already taken, with who took it and when, and fills in the brief (template: [../plugins/cmux-agent-workflow/templates/lead-brief.md](../plugins/cmux-agent-workflow/templates/lead-brief.md)). The brief says what the ticket is, which decisions are closed, what is still open, what the lead may do without asking, the hard rules for this ticket, how questions are reported, and what "done" means. If writing the brief turns up a gap, the orchestrator asks me before the lead starts, so the lead does not begin on a guess.

### 3. Launch

```bash
ticket launch <ticket>
```

`ticket launch` refuses while the brief still has lines copied unchanged from the template, and it refuses to start a second lead for the same ticket. By default it opens a cmux workspace for the lead, starts the lead as a Claude Code background session, and shows it in the workspace's terminal:

```bash
cmux workspace create --name "<ticket> <short title>" --cwd <repo>/.claude/worktrees/<ticket> --json \
  --shell "ticket attach <ticket>"
cmux workspace <ws id> update --description "<the brief's Summary line>"
cmux workspace group <Leads group id> add --workspace <ws id>
cd <repo>/.claude/worktrees/<ticket>
CMUX_TUI_TERMINAL_ID=<its terminal id> claude --bg -n lead-<ticket> --model opus --effort high \
  --disallowedTools EnterWorktree -- "Read <repo>/docs/briefs/lead-<ticket>.md in full, then start."
```

The terminal's own command is `ticket attach <ticket>`: it waits until `lead-<ticket>` runs, then becomes the real `claude attach lead-<ticket>`. It does not type `claude attach` into a shell because in a cmux 2 terminal `claude` is cmux's wrapper, which opens a new session instead of attaching ([known-issues.md](known-issues.md), issue 3). After opening, `ticket launch` checks what the workspace shows, and warns when it runs some other Claude session.

The workspace comes first so the lead can start with that workspace's terminal as its cmux identity, and without the orchestrator's. A cmux command the lead runs without a target then lands in its own workspace, not in mine or in whatever I am looking at ([known-issues.md](known-issues.md), bug 2).

A background session belongs to Claude Code, not to the terminal. If it crashes, Claude Code restarts it within seconds with the same conversation, and closing or quitting cmux only detaches the view. `--disallowedTools EnterWorktree` matters: in my tests a background session sometimes created its own extra worktree, and the lead has to stay in the ticket's worktree. `ticket launch --interactive` runs the lead in the workspace's terminal instead, the way I worked before.

cmux 2 does not move my focus to a new workspace unless a command asks for it with `--focus`. `-n lead-<ticket>` gives the session a name the orchestrator can message. Right after, it sends the lead a short first message: which decisions are closed, which phase to start with, and what it may not do (push, open a PR, publish).

I only talk to the orchestrator, so I read the leads from the orchestrator's row in the cmux sidebar. Each lead has a pill there, like `T2 · 3 implementer · 40%`. Its colour comes from the cmux state of the entry: busy while the lead works, waiting when it needs an answer or a nudge (a permission, a question, silence, a rate limit), info when it is idle, error when it failed, is gone, loops or gets stuck, and success when it is done. The lead's own row shows its phase in the same colour. While the lead runs, the pill is tied to its process, so a lead that dies does not leave a stale pill behind; the watchdog draws it again when Claude Code restarts the lead. Errors and "done" stay until the condition changes or the ticket closes. The orchestrator's log collects the leads' milestones, finished subagents and watchdog alerts. The orchestrator keeps its own normal workspace row. The lead workspaces sit in a separate collapsed cmux group called "Leads", so they take one row until I open the group to look at a lead in detail. There each lead has its own row: the description from the brief, phase, progress bar, log, branch, folder and PR. The lead updates both with `ticket sidebar phase|log`. Every lead uses the same phase names and progress (1 gap-finder to 6 guardian, then done), so I can compare leads without opening them. The plugin's hooks add a line each time a subagent starts or finishes. cmux 2 draws a short row by default (name, icon, progress); the README lists the row settings that show the pills, the log, the branch, the folder and the PR.

### 4. Watch

The orchestrator does not poll. Leads message it with `SendMessage` when they finish a phase, hit a question or break. When I ask for a status, or a lead has been quiet longer than its phase should take, it looks before it writes anything: `ListAgents` says whether the lead is busy, and `cmux terminal <terminal id> screen read` shows what it is doing.

Usually a quiet lead is running a long test suite or waiting on a permission prompt. Only I can answer a prompt, so the orchestrator tells me which workspace is asking and what. If the lead is stuck, going around in circles or waiting for something that will never come, the orchestrator sends it one concrete next step. If the session died, it starts a new lead in the same worktree with the same brief. The registry holds the decisions and the log of every subagent launched, so the new lead continues from there.

`ticket watch` does the looking for me. `ticket launch` and `ticket restore` start it in its own cmux workspace, inside the leads group, whenever it is not running, and restart it when it still runs an older plugin version after an update. Every 60 seconds it reads `claude agents --json` and a heartbeat file that the plugin's hooks write on every tool call, and it reports a lead that is waiting on a permission prompt, idle, failed, stopped by a rate limit, gone, looping (the same tool call 5 times among its last 8, which it reports and never restarts), or busy with no activity for 15 minutes. Each alert changes the lead's pill in the orchestrator's row and adds a log line and a cmux notification there, which I see at once. It also sends the orchestrator a `cmux agent message` to its terminal. cmux delivers that message at the agent's next turn: when the orchestrator is busy it reads the alert at its next tool call, and when it is idle the alert waits until I write to it. It alerts once per change, and it waits one more check before calling a lead gone, because a crashed background lead is back within about 15 seconds. For a lead that is busy with no activity, the orchestrator sends it one `SendMessage` asking for its status: that is how a background session gets messages, so the watchdog cannot nudge it directly. If the lead is still silent 10 minutes later, the watchdog stops it and resumes the same session, at most twice an hour; after that it only reports. It never answers a prompt and never types into a terminal.

### 5. Carry questions and answers

A lead writes each open question in its registry and messages the orchestrator. The orchestrator does not answer it, even when the answer looks obvious. It collects the questions from all the leads, brings them to me together, and passes my answer back to the lead as I gave it, with the date. The lead records it in the registry. When the lead's permissions do not let it write there, the orchestrator writes the entry. Meanwhile the lead keeps working on whatever does not depend on the answer.

The plugin makes sure nothing in a lead waits on a screen I am not looking at. If a lead tries `AskUserQuestion`, a hook blocks it and forwards the questions to the orchestrator. If a lead hits a permission prompt (a new command, or a push that the outward-action hook stops), a `PermissionRequest` hook sends the orchestrator the tool and the exact command and waits up to 10 minutes. The orchestrator shows it to me, and only with my answer for that request runs `ticket approve <ticket> <id> yes` or `no`. A "yes" makes Claude Code ask me to confirm in the orchestrator's own prompt, so no agent can approve on its own. With no answer, the request is denied. The lead's screen still shows Claude Code's own prompt, so if someone answers there first, the request leaves `ticket pending` and the orchestrator is told there is nothing to approve. The hooks act only in the lead's own session: when the orchestrator `cd`s into a lead's worktree to look at it, its own prompts stay its own. Opening a folder Claude Code does not trust yet still needs me once in that folder: `ticket launch` reports it to the orchestrator instead of leaving a lead stuck on the trust prompt.

How a question is worded and how it gets answered is personal, so my format is not in this repo. Write yours in the "Questions" section of the brief template, and every lead will use it.

### 6. Check the "done"

When a lead sends "done <ticket>", the orchestrator checks each claim before it tells me anything:

- `git log origin/main..<branch>`: the commits exist, each is small and about one topic, and none carries an AI attribution line.
- `git diff origin/main...<branch> --stat -- tests/`: no existing test file changed, and the new tests are in new files.
- It runs the test suite on the branch head itself and compares the linter count with main.
- If the ticket claims a speed-up, it runs the benchmark with the documented command and compares each flow with main, in seconds.
- `git diff --cached --name-only` in the worktree: nothing under `docs/` is staged.

I get the result with every difference from what the lead reported. Once its own run had dozens of failures in one test file that the lead's run did not have. It ran that file alone three times, all green, traced the failures to tests that depended on the clock and broke under load, and proposed a ticket for the flaky tests instead of touching them.

### 7. Ship

Each step here needs its own OK from me. An OK for the PR is not an OK for the merge. The plugin's PreToolUse hook enforces this: before a push, a PR change, a tag, a release, a chat send, a ticket write or a page publish, Claude Code stops and shows me the command, even in auto mode. The orchestrator still asks in the chat first. The prompt is a second lock, for the times it forgets.

1. Push the branch and open the PR, with no AI attribution in the body.
2. Wait for CI to pass. GitHub does not re-run CI when only a PR's base branch changes, so after retargeting a PR the orchestrator closes and reopens it.
3. Merge. In my setup a merge deploys, so this is the moment users get the change.
4. Tag and release: `git tag -a vX.Y.Z`, push the tag, follow the release workflow until it finishes.
5. Check what is live by asking the running server for its version, instead of trusting the workflow's green check.
6. Publish the page, first to a TEST copy that I open in the browser, then, after another OK, to the page its users have.

### 8. Close

For me a merged ticket is not a finished one. The ticket stays open until the person who asked for it confirms it does what they wanted. When they do and I say so, the orchestrator cleans up:

```bash
ticket close <ticket>
```

`ticket close` refuses if the worktree has uncommitted changes. It closes the cmux workspace that runs in the worktree, stops and removes the lead's background session (Claude Code keeps its conversation), removes the worktree and deletes the branch once the branch, or its PR, is merged. An unmerged branch is kept; `--force` closes the ticket anyway and still keeps the branch.

The brief and the registry stay in `docs/`. It reminds me which of those files I still have to commit myself.

## After cmux or the Mac restarts

[known-issues.md](known-issues.md) explains the two cmux bugs behind this section and lists, case by case, what recovers by itself and what is still manual.

The idea comes from a demo of the Rex terminal by reemus_dev (https://www.youtube.com/watch?v=zZYWQRE-0xs, 12:12 to 13:13): record which pane runs which agent and session id, and when the app comes back, run `claude --resume <id>` in that pane. Here the record is the ticket's state file (`.claude/tickets/<KEY>.env`, with its `SESSION_ID`).

On cmux 2.0.0, quitting and reopening brought every Claude tab back running (bug 1 is gone), so the orchestrator starts by itself and runs `ticket restore`.

What I measured earlier on cmux 0.65.2 after quitting and reopening it:

- cmux reopened every workspace. A background lead kept running the whole time, and its workspace came back attached to it.
- Interactive Claude sessions came back as plain shells, even though cmux had saved an automatic resume command for them. The cmux changelog lists a fix after 0.65.2 ("Claude tabs no longer come back as plain shells").
- Resume commands set from the CLI are kept for manual restore: cmux does not run them by itself.
- On a second test, cmux re-attached the background leads' workspaces by itself (`claude attach <session id>`) and resumed the interactive leads, but not the orchestrator, which I had to start again with `claude --continue`.
- Sidebar pills are not saved across a restart, and workspace groups come back expanded.

So `ticket restore` closes the gap without waiting for cmux. It also draws every lead's pill again in the orchestrator's row from the saved phase, progress and last alert, puts lead workspaces back in the group, and collapses the group. Two details it handles: with any extra flag, `claude --bg --resume <id>` starts a copy under a new id instead of continuing the session, and on cmux 0.x the `claude` first on PATH was a wrapper that added a flag, so `ticket` calls the real binary for the resume. A resumed lead also gets its workspace's terminal as its cmux identity. A background lead's workspace counts as healthy when a `claude attach lead-<KEY>` process runs; cmux's own status pill only appears once the attached session does something.

## Several tickets at once

Two or three leads usually run at the same time, each in its own worktree. Keeping them out of each other's way is the orchestrator's job:

- Leads never talk to each other. If one lead needs something another one learned, the orchestrator passes it on.
- A file that several tickets touch has a single owner. In my repo only the page-integrator agent edits the page build script, so two tickets never fight over it.
- When one ticket builds on another, the second branch starts from the first and its PR targets the first branch. After the first one merges, the orchestrator rebases the second onto main and retargets its PR.
- When one part of a change is riskier than the rest, it proposes moving that part to its own PR. I did this with a caching change: the rest of the speed work shipped first, and the cache shipped a release later, after a live test.
- It agrees the merge and release order with me, so two releases never go out on top of each other.
- A follow-up on a ticket goes back to the same lead, in the same workspace and worktree, where the context already is.

## What it keeps track of

At any moment it should be able to tell me, from its memory files:

- what is live: the version of each service, and which page is for whom;
- the open PRs and their CI state;
- the open workspaces and what each lead is doing;
- who we are waiting on, by role (operations lead, finance, system admin, SRE), and for what;
- which decisions I still owe.

Every rule in memory keeps the reason I gave for it. "Never send chat messages" is stored together with "once I said 'send a new one', meaning a new draft, and a message went out to a coworker". With the reason next to it, a later session can apply the rule to cases the rule does not spell out.

## What it never does

- Write product code or tests. The subagents under each lead do that.
- Decide a product, data or security question for me. The one exception is a purely visual tweak (font size, spacing, colour): it may pick one and show me the result on a test page.
- Send a chat message. It only creates drafts, one per conversation, and before replacing a draft it checks whether I already sent the previous one.
- Post anything (a PR review, a ticket comment, a wiki page) unless I asked for that exact post. It shows me the exact text first.
- Push, merge, tag, release or publish without an OK for that specific action.
- Commit the `docs/` folder. I commit docs myself, and a git hook blocks agents from staging it. When a doc needs committing, the orchestrator gives me the one-line command to run.
- Print secrets. It may use `.env` but never prints it, and the same goes for the `CMUX_*` environment variables, which carry tokens.
- Take a message from a lead or another session as my approval. If a lead writes "Santiago already said OK", the orchestrator still asks me.
- Invent a result. If a lead has not answered yet, it says the lead is still running. If it passed something on wrong, it says so and corrects it.

## Long sessions and handoffs

The orchestrator runs for days. When its context fills up, Claude Code summarizes the older part and the session continues. That works, but a summary loses detail, so at natural breaks I ask for a handoff file: role, hard rules, what is live, open PRs, open workspaces and their state, what waits on whom, what needs my decision next, and the first thing to do (usually: give me a status and wait). A fresh session reads it in full before doing anything. Leads have the same safety net in their registries, which is why a lead can be restarted without losing its decisions.

## When something went wrong

- A lead offered several ways to make a slow flow faster, and I picked one whose cost was described only as "slower". The orchestrator's benchmark then showed one flow about a second slower than main. I asked to undo it, and the lead rebuilt the branch without those commits. Since then, any option that trades speed comes with the seconds against main before I choose.
- A lead asked me its questions on its own screen, and I had to go to its workspace to answer. Now every brief says questions go through the orchestrator.
- The chat tool keeps one draft per conversation, so a new draft replaces mine. The orchestrator now checks whether I already sent or deleted the previous draft before it writes another one.

## Setting up your own

1. Open a cmux workspace on your repo's main checkout and start Claude Code with a name: `claude -n orchestrator`.
2. Write down your rules for it, as memory files or in `CLAUDE.md`: what it may do alone, what needs your OK, what it never does. Put the reason next to each rule.
3. Install the plugin (see the [README](../README.md)) and fill in the "Questions" section of [the brief template](../plugins/cmux-agent-workflow/templates/lead-brief.md) with your own format.
4. If you want agents kept out of a folder, add a hook for it. Mine blocks agents from staging `docs/`.
5. Start with one ticket and one lead. Add a second lead once the first one runs without you watching it.
