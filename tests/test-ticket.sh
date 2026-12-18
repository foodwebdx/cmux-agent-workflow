#!/usr/bin/env bash
# The ticket command: start, launch, sidebar, status, pending/approve, watch, restore and close, against scratch
# repos and the cmux/claude/gh stubs from lib.sh.
. "$(dirname "$0")/lib.sh"
export TICKET_BASE=main TICKET_NO_WATCH=1 TICKET_ORCHESTRATOR=ws_1 TICKET_ORCHESTRATOR_TERMINAL=term_1 TICKET_VIEW_WAIT=0

## start
R=$(new_repo start)
out=$(cd "$R" && ticket start T1 demo "Demo ticket" 2>&1)
WT="$R/.claude/worktrees/T1"
check "start: creates the worktree on feat/<KEY>-<slug> from the base" '[ "$(git -C "$WT" rev-parse --abbrev-ref HEAD)" = feat/T1-demo ] && [ "$(git -C "$WT" rev-parse HEAD)" = "$(git -C "$R" rev-parse main)" ]'
check "start: saves branch and title in the ticket state" 'grep -qx "BRANCH=feat/T1-demo" "$R/.claude/tickets/T1.env" && grep -qx "TITLE=Demo ticket" "$R/.claude/tickets/T1.env"'
check "start: creates the registry, the brief and the shared lead rules" '[ -f "$R/docs/decisions/T1.md" ] && [ -f "$R/docs/briefs/lead-T1.md" ] && [ -f "$R/docs/briefs/_shared-lead-rules.md" ]'
check "start: the brief is the fenced template with <ticket> filled in" 'head -n 1 "$R/docs/briefs/lead-T1.md" | grep -q "^# Lead brief: " && grep -q "lead-T1" "$R/docs/briefs/lead-T1.md" && ! grep -q "<ticket>" "$R/docs/briefs/lead-T1.md" && ! grep -q "^\`\`\`" "$R/docs/briefs/lead-T1.md"'
check "start: the brief and the shared rules ask for the standard phases, not free text" '(for f in "$R/docs/briefs/lead-T1.md" "$R/docs/briefs/_shared-lead-rules.md"; do grep -q "ticket sidebar phase" "$f" && grep -q "1 gap-finder" "$f" && grep -q "3 implementer" "$f" && grep -q "6 guardian" "$f" && grep -q "ticket sidebar phase done" "$f" && ! grep -q "sidebar status \"<phase>\"" "$f" || exit 1; done)'
check "start: the brief's fixed \"How to work\" lines hold no placeholder (launch would count them as unfilled)" '! awk "/^## How to work/{s=1; next} /^## /{s=0} s" "$R/docs/briefs/lead-T1.md" | grep -q "<"'
check "start: copies the generic agent rules when the repo has none" '[ -f "$R/.claude/agent-rules.md" ]'
check "start: no .gitignore warning when both folders are ignored" '! grep -q warning <<<"$out" && grep -q "Next: fill docs/briefs/lead-T1.md" <<<"$out"'
out=$(cd "$R" && ticket start T1 demo "Again" 2>&1)
check "start: refuses a ticket that is already started" 'grep -q "ticket T1 already started" <<<"$out"'
out=$(cd "$R" && ticket start "bad key" demo "x" 2>&1)
check "start: refuses an invalid key" 'grep -q "invalid ticket key" <<<"$out"'
out=$(cd "$R" && ticket start T2 "bad/slug" "x" 2>&1)
check "start: refuses an invalid slug" 'grep -q "invalid slug" <<<"$out"'
out=$(cd "$R" && ticket start T2 two "two
lines" 2>&1)
check "start: refuses a title with a newline" 'grep -q "the title must be one line" <<<"$out" && [ ! -e "$R/.claude/tickets/T2.env" ]'
mkdir -p "$R/.claude/worktrees/T3"
out=$(cd "$R" && ticket start T3 three "x" 2>&1)
check "start: refuses when the worktree folder exists" 'grep -q "already exists" <<<"$out"'
out=$(cd "$R" && TICKET_BASE=nope ticket start T4 four "x" 2>&1)
check "start: refuses an unknown base" 'grep -q "base nope not found" <<<"$out"'
out=$(cd "$WT" && ticket start T5 five "From the worktree" 2>&1)
check "start: works from inside a worktree, creating the new one under the main checkout" '[ -d "$R/.claude/worktrees/T5" ] && [ -f "$R/docs/briefs/lead-T5.md" ]'
out=$(cd "$T" && ticket start T6 six "x" 2>&1)
check "start: refuses outside a git repository" 'grep -q "not inside a git repository" <<<"$out"'

R2=$(new_repo ownrules)
mkdir -p "$R2/.claude" && echo "# our rules" >"$R2/.claude/team-rules.md"
out=$(cd "$R2" && ticket start T1 demo "x" 2>&1)
check "start: keeps the repo's own rules file and adds no generic one" 'grep -q "kept the repo.s own agent rules (.claude/team-rules.md)" <<<"$out" && [ ! -e "$R2/.claude/agent-rules.md" ]'
R3=$(new_repo customrules)
out=$(cd "$R3" && TICKET_AGENT_RULES=.claude/x-rules.md ticket start T1 demo "x" 2>&1)
check "start: TICKET_AGENT_RULES names where the generic rules go" '[ -f "$R3/.claude/x-rules.md" ] && [ ! -e "$R3/.claude/agent-rules.md" ]'
R4=$(new_repo noignore)
git -C "$R4" rm -q .gitignore && git -C "$R4" commit -q -m "no ignore"
out=$(cd "$R4" && ticket start T1 demo "x" 2>&1)
check "start: warns when the ticket folders are not in .gitignore" 'grep -q "warning: .claude/worktrees/ is not in .gitignore" <<<"$out" && grep -q "warning: .claude/tickets/ is not in .gitignore" <<<"$out"'
echo "# kept" >"$R4/docs/briefs/_shared-lead-rules.md"
out=$(cd "$R4" && ticket start T2 two "x" 2>&1)
check "start: never overwrites an existing shared rules file" 'grep -q "kept existing" <<<"$out" && [ "$(cat "$R4/docs/briefs/_shared-lead-rules.md")" = "# kept" ]'

## launch
R=$(new_repo launch)
(cd "$R" && ticket start T1 demo "Demo ticket" >/dev/null && ticket start T2 two "Two" >/dev/null)
WT="$R/.claude/worktrees/T1"
reset_stubs
out=$(cd "$R" && ticket launch T1 2>&1)
check "launch: refuses while the brief has template lines" 'grep -q "brief still has [0-9]* unfilled template lines" <<<"$out" && [ ! -s "$STUB/claude.log" ]'
fill_brief "$R" T1
workspace_at ws_7 "$WT"
out=$(cd "$R" && ticket launch T1 2>&1)
check "launch: refuses when a workspace already runs in the worktree" 'grep -q "a workspace already runs in this worktree (ws_7)" <<<"$out"'
rm -f "$STUB/workspaces.json"
agent lead-T1 aaaaaaaa-0000-0000-0000-000000000000 123 busy
out=$(cd "$R" && ticket launch T1 2>&1)
check "launch: refuses a second lead while one runs" 'grep -q "lead-T1 is already running" <<<"$out" && ! grep -q -- "--bg" "$STUB/claude.log"'
reset_stubs
echo "Error: workspace not trusted" >"$STUB/bg-fail"
out=$(cd "$R" && ticket launch T1 2>&1)
check "launch: an untrusted folder gives the owner's step, not a stuck lead" 'grep -q "does not trust .*Ask the owner to open Claude there once" <<<"$out"'
reset_stubs
echo "boom" >"$STUB/bg-fail"
out=$(cd "$R" && ticket launch T1 2>&1)
check "launch: any other claude --bg failure is reported as it is" 'grep -q "claude --bg failed: boom" <<<"$out" && ! grep -q "^MODE=" "$R/.claude/tickets/T1.env"'
check "launch: after a failed claude --bg, the workspace it opened is closed again" 'grep -q "^workspace ws_[0-9]* close$" "$STUB/cmux.log" && ! grep -q "send --text claude attach" "$STUB/cmux.log"'
reset_stubs
out=$(cd "$R" && ticket launch T1 2>&1)
sid=$(sed -n 's/^SESSION_ID=//p' "$R/.claude/tickets/T1.env")
check "launch (bg): starts claude --bg named lead-<KEY>, opus/high, without EnterWorktree" 'grep -q -- "^--bg -n lead-T1 --model opus --effort high --disallowedTools EnterWorktree -- Read .*lead-T1.md in full, then start.$" "$STUB/claude.log"'
check "launch (bg): saves MODE and the session id claude agents reports" 'grep -qx "MODE=bg" "$R/.claude/tickets/T1.env" && [ -n "$sid" ] && [ "$sid" = "$(jq -r ".[0].sessionId" "$STUB/agents.json")" ]'
check "launch (bg): opens a workspace first (cmux does not focus it) whose own command is ticket attach" 'grep -qx "workspace create --name T1 Demo ticket --cwd $WT --json --shell $PLUGIN/bin/ticket attach T1" "$STUB/cmux.log" && ! grep -q " send --text " "$STUB/cmux.log"'
check "launch (bg): says when the workspace does not show the lead yet" 'grep -q "T1: warning: workspace ws_101 does not show lead-T1 yet" <<<"$out"'
check "launch (bg): the lead runs with the cmux identity of its own workspace's terminal (cmux #31224)" 'grep -qx "CMUX_TUI_TERMINAL_ID=term_101" "$STUB/bg-env"'
check "launch (bg): the workspace gets the brief's summary and goes into the Leads group" 'grep -qx "workspace ws_101 update --description lead-T1: test ticket" "$STUB/cmux.log" && grep -qx "workspace group grp_1 add --workspace ws_101" "$STUB/cmux.log"'
check "launch (bg): the orchestrator's row gets the lead's pill and a log line" 'grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --pid 999" "$STUB/cmux.log" && grep -qx "workspace ws_1 log append --level info --source lead-T1 -- lead-T1 launched (bg): Demo ticket" "$STUB/cmux.log"'
check "launch (bg): the lead's own sidebar starts at phase starting" 'grep -qx "status set phase starting --target ws_101 --state busy --pid 999" "$STUB/cmux.log" && grep -qx "workspace ws_101 progress set 0 --label brief" "$STUB/cmux.log"'
check "launch (bg): tells the orchestrator how to message the lead" 'grep -q "Launched lead-T1 (bg) in workspace ws_101. Message it with SendMessage to lead-T1." <<<"$out"'

R5=$(new_repo launchnopid)
(cd "$R5" && ticket start T1 demo "Demo" >/dev/null); fill_brief "$R5" T1
reset_stubs; touch "$STUB/bg-nopid"
out=$(cd "$R5" && ticket launch T1 2>&1); rc=$?
check "launch (bg): completes when claude agents does not show the new lead's pid yet" '[ $rc -eq 0 ] && grep -q "Launched lead-T1 (bg)" <<<"$out" && grep -q "^SESSION_ID=" "$R5/.claude/tickets/T1.env" && ! grep -q "^LEAD_PID=" "$R5/.claude/tickets/T1.env" && grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --keep" "$STUB/cmux.log"'
fill_brief "$R" T2
reset_stubs
out=$(cd "$R" && TICKET_MODEL=sonnet TICKET_EFFORT=low ticket launch T2 --interactive 2>&1)
sid2=$(sed -n 's/^SESSION_ID=//p' "$R/.claude/tickets/T2.env")
check "launch (interactive): saves a lowercase uuid as SESSION_ID before the lead starts" '[[ $sid2 =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] && grep -qx "MODE=interactive" "$R/.claude/tickets/T2.env"'
check "launch (interactive): the workspace runs claude with that id, the model, effort and name" 'grep "^terminal term_[0-9]* send" "$STUB/cmux.log" | grep -q -- "--text claude --session-id $sid2 --model sonnet --effort low -n lead-T2 .* --wait none$"'
check "launch (interactive): no background session is started" '[ ! -s "$STUB/claude.log" ] || ! grep -q -- "--bg" "$STUB/claude.log"'
out=$(cd "$R" && ticket launch T2 --bogus 2>&1)
check "launch: rejects an unknown flag" 'grep -q "^Usage:" <<<"$out"'

R=$(new_repo launch2)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null); fill_brief "$R" T1
reset_stubs
echo '[]' >"$STUB/groups.json"
(cd "$R" && env -u TICKET_ORCHESTRATOR -u TICKET_ORCHESTRATOR_TERMINAL CMUX_TUI_TERMINAL_ID=term_9 CMUX_WORKSPACE_ID=OLD-UUID \
  CMUX_SURFACE_ID=OLD-SURFACE CMUX_TUI_SOCKET=/tmp/s.sock ticket launch T1 >/dev/null 2>&1)
check "launch: remembers the workspace and terminal it was run from as the orchestrator's" '[ "$(cat "$R/.claude/tickets/_orchestrator")" = ws_42 ] && [ "$(cat "$R/.claude/tickets/_orchestrator_terminal")" = term_9 ]'
check "launch: the background lead gets none of the orchestrator's cmux ids, only the socket and its own terminal (cmux #31224)" '[ "$(grep -c . "$STUB/bg-env")" -eq 2 ] && grep -qx "CMUX_TUI_SOCKET=/tmp/s.sock" "$STUB/bg-env" && grep -q "^CMUX_TUI_TERMINAL_ID=term_[0-9]*$" "$STUB/bg-env" && ! grep -q term_9 "$STUB/bg-env"'
check "launch: creates the Leads group collapsed when it is missing" 'grep -qx "workspace group create --name Leads --collapse --reuse --json" "$STUB/cmux.log" && grep -q "^workspace group grp_2 add --workspace ws_[0-9]*$" "$STUB/cmux.log"'
R=$(new_repo launch2b)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null); fill_brief "$R" T1
reset_stubs
(cd "$R" && CMUX_TUI_TERMINAL_ID=term_9 ticket launch T1 >/dev/null 2>&1)
check "launch: TICKET_ORCHESTRATOR and TICKET_ORCHESTRATOR_TERMINAL win over the terminal it was run from" '[ ! -e "$R/.claude/tickets/_orchestrator" ] && [ ! -e "$R/.claude/tickets/_orchestrator_terminal" ]'
R=$(new_repo launch3)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null); fill_brief "$R" T1
reset_stubs
(cd "$R" && env -u TICKET_ORCHESTRATOR ticket launch T1 >/dev/null 2>&1)
check "launch: outside a cmux terminal it does not guess the orchestrator" '[ ! -e "$R/.claude/tickets/_orchestrator" ] && ! grep -q "caller" "$STUB/cmux.log"'
R=$(new_repo oldcmux)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null); fill_brief "$R" T1
reset_stubs
echo "cmux 0.65.3 (abc)" >"$STUB/version"
out=$(cd "$R" && ticket launch T1 2>&1); rc=$?
check "launch: refuses cmux older than 2.0 and points to plugin 0.4.x" '[ $rc -ne 0 ] && grep -q "needs cmux 2.0 or later (found: 0.65.3). With cmux 0.x, stay on cmux-agent-workflow 0.4.x." <<<"$out" && [ ! -s "$STUB/claude.log" ]'
out=$(cd "$R/.claude/worktrees/T1" && ticket sidebar phase 1 2>&1); rc=$?
check "sidebar: refuses cmux older than 2.0 too" '[ $rc -ne 0 ] && grep -q "needs cmux 2.0" <<<"$out"'
out=$(cd "$R" && ticket status 2>&1); rc=$?
check "status (git only) works whatever the cmux version" '[ $rc -eq 0 ] && grep -q "^T1 " <<<"$out"'

## sidebar
R=$(new_repo sidebar)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
WT="$R/.claude/worktrees/T1"
reset_stubs
workspace_at ws_7 "$WT"
(cd "$WT" && ticket sidebar status tests first)
check "sidebar status: sets the lead's phase and the orchestrator's pill" 'grep -qx "status set phase tests first --target ws_7 --state busy --keep" "$STUB/cmux.log" && grep -qx "status set lead-T1 T1 · tests first --target ws_1 --state busy --keep" "$STUB/cmux.log" && grep -qx "PHASE=tests first" "$R/.claude/tickets/T1.env"'
(cd "$WT/" && ticket sidebar progress 0.4 implementer)
check "sidebar progress: sets the bar, the phase and the pill with the percentage" 'grep -q "^workspace ws_7 progress set 0.4 --label implementer$" "$STUB/cmux.log" && grep -qx "PROGRESS=40" "$R/.claude/tickets/T1.env" && grep -qx "status set lead-T1 T1 · implementer · 40% --target ws_1 --state busy --keep" "$STUB/cmux.log"'
for p in "1|1 gap-finder|0.1|10" "2|2 tests|0.25|25" "3|3 implementer|0.4|40" "4|4 page|0.6|60" "5|5 verifier|0.75|75" "6|6 guardian|0.9|90" "done|done|1|100"; do
  IFS='|' read -r arg name value pct <<<"$p"
  state=busy; [ "$arg" = done ] && state=success
  rm -f "$STUB/cmux.log"
  (cd "$WT" && ticket sidebar phase "$arg")
  check "sidebar phase $arg: status, bar, state and pill read \"$name\" at $pct%" 'grep -qx "status set phase $name --target ws_7 --state $state --keep" "$STUB/cmux.log" && grep -qx "workspace ws_7 progress set $value --label $name" "$STUB/cmux.log" && grep -qx "PHASE=$name" "$R/.claude/tickets/T1.env" && grep -qx "PROGRESS=$pct" "$R/.claude/tickets/T1.env" && grep -qx "status set lead-T1 T1 · $name · $pct% --target ws_1 --state $state --keep" "$STUB/cmux.log"'
done
rm -f "$STUB/cmux.log"
(cd "$R" && ticket sidebar --ticket T1 phase 2)
check "sidebar --ticket ... phase: works from the main checkout" 'grep -qx "status set phase 2 tests --target ws_7 --state busy --keep" "$STUB/cmux.log"'
for bad in 0 7 implementer "3 x"; do
  rm -f "$STUB/cmux.log"
  out=$(cd "$WT" && ticket sidebar phase $bad 2>&1); rc=$?
  check "sidebar phase $bad: refused with the list, nothing set" '[ $rc -ne 0 ] && grep -qE "phase must be one of: 1 \(gap-finder\).*done|phase takes one value" <<<"$out" && ! grep -qE "status set|progress set" "$STUB/cmux.log" 2>/dev/null && grep -qx "PHASE=2 tests" "$R/.claude/tickets/T1.env"'
done
out=$(cd "$WT" && ticket sidebar phase 2>&1); rc=$?
check "sidebar phase with no value: refused" '[ $rc -ne 0 ] && grep -q "phase must be one of" <<<"$out"'
rm -f "$STUB/cmux.log"
(cd "$WT" && ticket sidebar log --level warning "tests are red")
check "sidebar log: logs in the lead's workspace and mirrors to the orchestrator" 'grep -qx "workspace ws_7 log append --level warning --source lead-T1 -- tests are red" "$STUB/cmux.log" && grep -qx "workspace ws_1 log append --level warning --source lead-T1 -- tests are red" "$STUB/cmux.log"'
rm -f "$STUB/cmux.log"
(cd "$WT" && ticket sidebar log --lead-only "detail")
check "sidebar log --lead-only: stays out of the orchestrator's row" 'grep -q "workspace ws_7 log append" "$STUB/cmux.log" && ! grep -q "ws_1 " "$STUB/cmux.log"'
rm -f "$STUB/cmux.log"
(cd "$R" && ticket sidebar --ticket T1 status review)
check "sidebar --ticket: works from the main checkout" 'grep -qx "status set phase review --target ws_7 --state busy --keep" "$STUB/cmux.log"'
out=$(cd "$R" && ticket sidebar status review 2>&1)
check "sidebar: refuses outside a worktree without --ticket" 'grep -q "not inside a ticket worktree; pass --ticket <KEY>" <<<"$out"'
rm -f "$STUB/workspaces.json" "$STUB/cmux.log"
out=$(cd "$WT" && ticket sidebar status x 2>&1); rc=$?
check "sidebar: with no workspace it says so and does not fail" '[ $rc -eq 0 ] && grep -q "no cmux workspace for T1; nothing shown" <<<"$out"'

## status
R=$(new_repo status)
out=$(cd "$R" && ticket status)
check "status: no tickets" '[ "$out" = "no open tickets" ]'
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
WT="$R/.claude/worktrees/T1"
reset_stubs
out=$(cd "$R" && ticket status)
check "status: one line with branch, ahead, clean, not launched, no workspace" 'grep -Eq "^T1 +feat/T1-demo +ahead=0 +clean +lead=not launched +workspace=-$" <<<"$out"'
echo x >"$WT/new.txt"
git -C "$WT" add new.txt && git -C "$WT" commit -q -m "one"
echo y >"$WT/dirty.txt"
workspace_at ws_7 "$WT"
printf 'MODE=bg\nSESSION_ID=s1\n' >>"$R/.claude/tickets/T1.env"
agent lead-T1 s1 123 busy
out=$(cd "$R" && ticket status)
check "status: counts commits ahead, dirty, the lead's condition and its workspace" 'grep -Eq "^T1 +feat/T1-demo +ahead=1 +dirty +lead=ok +workspace=ws_7$" <<<"$out"'
echo '[{"id":"term_7"}]' >"$STUB/terminals.ws_7"
root=$(fake_terminal term_7 "claude --model opus")
out=$(cd "$R" && ticket status)
check "status: a workspace running another Claude session is flagged" 'grep -Eq "workspace=ws_7 \(stray session in workspace\)$" <<<"$out"'
end_terminal "$root"
root=$(fake_terminal term_7 "/opt/claude --mcp-config x --settings y attach lead-T1")
out=$(cd "$R" && ticket status)
check "status: cmux's wrapper form (options, then attach) is a stray session, not the lead" 'grep -Eq "workspace=ws_7 \(stray session in workspace\)$" <<<"$out"'
end_terminal "$root"
root=$(fake_terminal term_7 "claude attach lead-T1")
out=$(cd "$R" && ticket status)
check "status: a workspace attached to the lead is not flagged" 'grep -Eq "workspace=ws_7$" <<<"$out"'
end_terminal "$root"
root=$(fake_terminal term_7 "claude attach s1")
out=$(cd "$R" && ticket status)
check "status: cmux re-attaching by session id counts as the lead too" 'grep -Eq "workspace=ws_7$" <<<"$out"'
end_terminal "$root"
rm -f "$STUB/terminals.ws_7" "$STUB/process.term_7"
rm -rf "$WT"
out=$(cd "$R" && ticket status)
check "status: a missing worktree" 'grep -Eq "ahead=- +no worktree" <<<"$out"'

## pending and approve
R=$(new_repo approve)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
out=$(cd "$R" && ticket pending)
check "pending: none" '[ "$out" = "no pending requests" ]'
out=$(cd "$R" && ticket approve T1 abc yes 2>&1)
check "approve: refuses a request id that is not a number" 'grep -q "invalid request id" <<<"$out"'
out=$(cd "$R" && ticket approve T1 123 maybe 2>&1)
check "approve: the answer must be yes or no" 'grep -q "answer must be yes or no" <<<"$out"'
out=$(cd "$R" && ticket approve T1 123 no 2>&1)
check "approve: refuses an unknown request" 'grep -q "no pending request 123 for T1" <<<"$out"'
mkdir -p "$R/.claude/tickets/T1.requests"
printf '{"id":"123","pid":%s,"tool":"Bash","input":{"command":"make"}}\n' "$$" >"$R/.claude/tickets/T1.requests/123.json"
out=$(cd "$R" && ticket approve T1 123 no 2>&1)
check "approve: writes the answer for the waiting hook" '[ "$(cat "$R/.claude/tickets/T1.requests/123.decision")" = no ] && grep -q "T1: request 123 answered no" <<<"$out"'

## watch: one check per call (--once)
R=$(new_repo watch)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
TS="$R/.claude/tickets"
printf 'MODE=bg\nSESSION_ID=s1\n' >>"$TS/T1.env"
now=$(date +%s)
beat() { echo "$1 ${2:-PostToolUse}" >"$TS/T1.heartbeat"; } # timestamp, event
watch() { (cd "$R" && ticket watch --once "$@" 2>&1); }
clear_watch() { rm -f "$TS/T1.alert" "$TS/T1.gone" "$TS/T1.nudge" "$TS/T1.restarts" "$TS/T1.loop"; rm -f "$STUB"/*.log; }
workspace_at ws_7 "$R/.claude/worktrees/T1"

clear_watch; agent lead-T1 s1 123 busy; beat "$now"
out=$(watch)
check "watch: a busy lead with recent activity is ok and silent" '[ -z "$out" ] && [ ! -e "$TS/T1.alert" ]'
clear_watch; agent lead-T1 s1 123 waiting running permission_prompt
out=$(watch)
check "watch: a lead waiting on a permission prompt is reported" 'grep -q "lead-T1 permission: waiting on a permission prompt" <<<"$out" && grep -qx "status set lead-T1 T1 · permission --target ws_1 --state waiting --pid 123" "$STUB/cmux.log" && grep -qx "status set phase starting --target ws_7 --state waiting --pid 123" "$STUB/cmux.log"'
check "watch: the alert also reaches the orchestrator as a notification and a message to its terminal" 'grep -q "^notify --workspace ws_1 --title lead-T1: permission" "$STUB/cmux.log" && grep -qx "agent message term_1 --from watchdog -- watchdog: lead-T1 waiting on a permission prompt" "$STUB/cmux.log"'
check "watch: the lead's own sidebar logs the alert" 'grep -qx "workspace ws_7 log append --level warning --source watchdog -- lead-T1: waiting on a permission prompt" "$STUB/cmux.log"'
rm -f "$STUB"/*.log
out=$(watch)
check "watch: the same condition is reported once" '[ -z "$out" ] && ! grep -q notify "$STUB/cmux.log" 2>/dev/null'
agent lead-T1 s1 123 busy; beat "$now"
rm -f "$STUB"/*.log
out=$(watch)
check "watch: back to ok, it logs working again and redraws the pill from the phase" '[ ! -e "$TS/T1.alert" ] && grep -q "watchdog: working again" "$STUB/cmux.log" && grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --pid 123" "$STUB/cmux.log" && grep -qx "status set phase starting --target ws_7 --state busy --pid 123" "$STUB/cmux.log"'
clear_watch; agent lead-T1 s1 123 idle
out=$(watch)
check "watch: an idle lead is reported as info, without a banner" 'grep -q "lead-T1 idle" <<<"$out" && grep -q -- "--desktop false" "$STUB/cmux.log"'
clear_watch; agent lead-T1 s1 123 idle
out=$(cd "$R" && env -u TICKET_ORCHESTRATOR_TERMINAL ticket watch --once 2>&1)
check "watch: with no orchestrator terminal known, the alert still lands as notification, pill and log" 'grep -q "^notify --workspace ws_1" "$STUB/cmux.log" && grep -q "status set lead-T1 T1 · idle" "$STUB/cmux.log" && ! grep -q "^agent message" "$STUB/cmux.log"'
clear_watch; agent lead-T1 s1 "" idle failed
out=$(watch)
check "watch: a failed session" 'grep -q "lead-T1 failed: the session failed" <<<"$out"'
clear_watch; agent lead-T1 s1 123 busy; beat "$now" ratelimit
out=$(watch)
check "watch: a rate limit" 'grep -q "lead-T1 ratelimit" <<<"$out"'
clear_watch; agent lead-T1 s1 123 busy; beat "$now"; echo "$now Bash 5/8: make test" >"$TS/T1.loop"
out=$(watch)
check "watch: a loop is reported with the repeated call" 'grep -q "lead-T1 loop: repeating the same call: Bash 5/8: make test" <<<"$out"'
clear_watch; agent lead-T1 s1 123 busy; beat "$now"; echo "$((now - 3600)) Bash 5/8: make test" >"$TS/T1.loop"
out=$(watch)
check "watch: a loop mark older than 10 minutes is ignored" '[ -z "$out" ]'
clear_watch; rm -f "$STUB/agents.json"
out=$(watch)
check "watch: a lead not found is not called gone on the first check" '[ -z "$out" ] && [ -e "$TS/T1.gone" ]'
out=$(watch)
check "watch: still not found on the next check, it is gone" 'grep -q "lead-T1 gone: no lead-T1 session found" <<<"$out"'
clear_watch; agent lead-T1 s1 "" idle
watch >/dev/null; out=$(watch)
check "watch: a session with no process is gone" 'grep -q "lead-T1 gone: lead-T1 has no running process" <<<"$out"'
clear_watch; drop_state "$TS/T1.env" MODE
out=$(watch)
check "watch: a ticket that was not launched is skipped" '[ -z "$out" ] && [ ! -s "$STUB/cmux.log" ]'
echo "MODE=bg" >>"$TS/T1.env"

# Silent lead: busy with no activity. First a nudge, then a restart in the same session, capped per hour.
clear_watch; agent lead-T1 s1 123 busy; beat $((now - 1800))
out=$(watch --stale 15)
check "watch silent: first the orchestrator is asked to nudge the lead" 'grep -q "lead-T1 silent: busy but no activity for 30 min. Orchestrator: send lead-T1 one SendMessage" <<<"$out" && [ -e "$TS/T1.nudge" ]'
out=$(watch --stale 15)
check "watch silent: no restart before --restart-after minutes" '[ -z "$out" ] && ! grep -q "^stop " "$STUB/claude.log"'
out=$(watch --stale 15 --restart-after 0)
check "watch silent: then the background lead is stopped and resumed in the same session" 'grep -q "^stop s1$" "$STUB/claude.log" && grep -q "^--bg --resume s1$" "$STUB/claude.log" && grep -q "lead-T1 restarted" <<<"$out"'
check "watch silent: the restart is counted and the heartbeat reset" '[ "$(grep -c . "$TS/T1.restarts")" -eq 1 ] && grep -q " restarted$" "$TS/T1.heartbeat" && [ ! -e "$TS/T1.nudge" ]'
clear_watch; agent lead-T1 s1 123 busy; beat $((now - 1800))
printf '%s\n%s\n' $((now - 600)) $((now - 300)) >"$TS/T1.restarts"
echo $((now - 3600)) >"$TS/T1.nudge"
out=$(watch --stale 15)
check "watch silent: after --max-restarts in the last hour it only reports" 'grep -q "lead-T1 stuck: still silent; already restarted 2 times in the last hour" <<<"$out" && ! grep -q "^stop " "$STUB/claude.log"'
clear_watch; agent lead-T1 s1 123 busy; beat $((now - 1800))
printf '%s\n' $((now - 7200)) $((now - 5000)) >"$TS/T1.restarts"
echo $((now - 3600)) >"$TS/T1.nudge"
out=$(watch --stale 15 --max-restarts 2)
check "watch silent: restarts older than an hour do not count" 'grep -q "lead-T1 restarted" <<<"$out"'
clear_watch; agent lead-T1 s1 123 busy; beat $((now - 1800))
drop_state "$TS/T1.env" MODE; echo "MODE=interactive" >>"$TS/T1.env"
echo $((now - 3600)) >"$TS/T1.nudge"
out=$(watch --stale 15)
check "watch silent: an interactive lead is never restarted" 'grep -q "lead-T1 stuck: still silent after the nudge; interactive leads are not restarted" <<<"$out" && ! grep -q "^stop " "$STUB/claude.log"'
drop_state "$TS/T1.env" MODE; echo "MODE=bg" >>"$TS/T1.env"

# Pill colours: the cmux state follows the condition; live states are tied to the lead's pid, the others stay.
pill_case() { # condition word, expected state, expected lifetime; the lead is set up by the caller
  out=$(watch)
  pw=$1 ps=$2 pl=$3
  check "watch pill: $pw shows as $ps, $pl" 'grep -qx "status set lead-T1 T1 · $pw --target ws_1 --state $ps $pl" "$STUB/cmux.log"'
}
clear_watch; agent lead-T1 s1 123 idle; pill_case idle info "--pid 123"
clear_watch; agent lead-T1 s1 123 busy; beat "$now" ratelimit; pill_case ratelimit waiting "--pid 123"
clear_watch; agent lead-T1 s1 "" idle failed; pill_case failed error --keep
clear_watch; agent lead-T1 s1 123 busy; beat "$now"; echo "$now Bash 5/8: make test" >"$TS/T1.loop"; pill_case loop error --keep
clear_watch; rm -f "$STUB/agents.json"; watch >/dev/null; pill_case gone error --keep
check "watch: a lead with no process has its LEAD_PID removed" '! grep -q "^LEAD_PID=" "$TS/T1.env"'
clear_watch; agent lead-T1 s1 123 busy; beat "$now"; watch >/dev/null
check "watch: saves the lead's pid as LEAD_PID" 'grep -qx "LEAD_PID=123" "$TS/T1.env"'
rm -f "$STUB/cmux.log"; out=$(watch)
check "watch: the same pid draws nothing again" '! grep -q "status set lead-T1" "$STUB/cmux.log" 2>/dev/null'
agent lead-T1 s1 456 busy; rm -f "$STUB/cmux.log"; out=$(watch)
check "watch: a new pid (crash restart, resume) redraws the pill and the lead's row tied to it" 'grep -qx "LEAD_PID=456" "$TS/T1.env" && grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --pid 456" "$STUB/cmux.log" && grep -qx "status set phase starting --target ws_7 --state busy --pid 456" "$STUB/cmux.log"'
clear_watch
out=$(cd "$R" && ticket watch --interval x 2>&1)
check "watch: rejects options that are not whole numbers" 'grep -q "take whole numbers" <<<"$out"'

## restore
R=$(new_repo restore)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
WT="$R/.claude/worktrees/T1"
TS="$R/.claude/tickets"
restore() { (cd "$R" && ticket restore "$@" 2>&1); }
reset_stubs
out=$(restore T1)
check "restore: a ticket that was not launched is left alone" 'grep -q "T1: not launched yet; nothing to restore" <<<"$out"'
printf 'MODE=bg\nSESSION_ID=s1\n' >>"$TS/T1.env"
agent lead-T1 s1 "" idle
out=$(restore T1)
check "restore (bg): a stopped lead is resumed from its session id, with no other flags" 'grep -q "^--bg --resume s1$" "$STUB/claude.log" && grep -q "T1: resumed lead-T1 in the background (session s1)" <<<"$out"'
check "restore (bg): its missing workspace is reopened running ticket attach" 'grep -qx "workspace create --name T1 Demo --cwd $WT --json --shell $PLUGIN/bin/ticket attach T1" "$STUB/cmux.log" && ! grep -q " send --text " "$STUB/cmux.log" && grep -q "T1: reopened workspace ws_" <<<"$out"'
check "restore (bg): the resumed lead's pid is saved and its pill is tied to it" 'grep -qx "LEAD_PID=999" "$TS/T1.env" && grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --pid 999" "$STUB/cmux.log"'
check "restore (bg): the resumed lead runs with the cmux identity of its reopened terminal" 'grep -q "^CMUX_TUI_TERMINAL_ID=term_[0-9]*$" "$STUB/bg-env"'
reset_stubs
agent lead-T1 s1 123 busy
workspace_at ws_7 "$WT"
claude_in ws_7
out=$(restore T1)
check "restore: a running lead in a live workspace is left alone" 'grep -q "T1: workspace ws_7 is running; left alone" <<<"$out" && ! grep -q -- "--resume" "$STUB/claude.log" && ! grep -q "workspace create" "$STUB/cmux.log"'
check "restore: that workspace is put back in the Leads group and its pill redrawn" 'grep -qx "workspace group grp_1 add --workspace ws_7" "$STUB/cmux.log" && grep -qx "status set lead-T1 T1 · starting --target ws_1 --state busy --pid 123" "$STUB/cmux.log"'
rm -f "$STUB/cmux.log"
echo '[{"id":"term_7"}]' >"$STUB/terminals.ws_7"
root=$(fake_terminal term_7 "claude --model opus")
out=$(restore T1)
check "restore: a live workspace running a stray Claude session is reported, not closed" 'grep -q "T1: warning: workspace ws_7 runs a Claude session that is not lead-T1; close it" <<<"$out" && grep -q "a Claude session in this workspace is not lead-T1" "$STUB/cmux.log" && ! grep -q "ws_7 close" "$STUB/cmux.log"'
end_terminal "$root"
rm -f "$STUB/terminals.ws_7" "$STUB/process.term_7"
claude_in ws_7
reset_stubs
agent lead-T1 s1 123 busy
workspace_at ws_7 "$WT" grp_1
claude_in ws_7
out=$(restore T1)
check "restore: a workspace already in the Leads group is not added again" 'grep -q "left alone" <<<"$out" && ! grep -q "group grp_1 add" "$STUB/cmux.log"'
reset_stubs
agent lead-T1 s1 123 busy
workspace_at ws_7 "$WT"
echo '[{"id":"term_7"}]' >"$STUB/terminals.ws_7"
echo '{"executable":"/bin/zsh","foreground_executable":"/opt/claude/versions/2.1.349"}' >"$STUB/process.term_7"
out=$(restore T1)
check "restore: a terminal whose foreground program is not the shell also counts as live" 'grep -q "left alone" <<<"$out"'
reset_stubs
agent lead-T1 s1 123 busy
workspace_at ws_7 "$WT"
echo '[{"id":"term_7"}]' >"$STUB/terminals.ws_7"
echo '{"executable":"/bin/zsh","foreground_executable":"/bin/zsh"}' >"$STUB/process.term_7"
out=$(restore T1)
check "restore: a workspace that shows a plain shell is closed and reopened" 'grep -qx "workspace ws_7 close" "$STUB/cmux.log" && grep -q "T1: closed ws_7 (it showed a plain shell)" <<<"$out" && grep -q "^workspace create" "$STUB/cmux.log"'
reset_stubs
drop_state "$TS/T1.env" SESSION_ID
agent lead-T1 "" "" idle
out=$(restore T1)
check "restore: a stopped lead with no saved session id is not guessed" 'grep -q "T1: lead-T1 is not running and no session id was saved; launch it again" <<<"$out" && ! grep -q -- "--resume" "$STUB/claude.log"'
echo "SESSION_ID=s1" >>"$TS/T1.env"
reset_stubs
drop_state "$TS/T1.env" MODE; echo "MODE=interactive" >>"$TS/T1.env"
agent lead-T1 s1 "" idle
out=$(restore T1)
check "restore (interactive): a stopped lead reopens with claude --resume in its workspace" 'grep -q "^terminal term_[0-9]* send --text claude --resume s1 --model opus --effort high -n lead-T1 --wait none$" "$STUB/cmux.log"'
reset_stubs
agent lead-T1 s1 123 busy
out=$(restore T1)
check "restore (interactive): a lead running outside its workspace gets no second one" 'grep -q "T1: lead-T1 runs outside its workspace; not opening a second one" <<<"$out" && ! grep -q "workspace create" "$STUB/cmux.log"'
drop_state "$TS/T1.env" MODE; echo "MODE=bg" >>"$TS/T1.env"
mv "$WT" "$T/moved-wt"
out=$(restore T1)
check "restore: a missing worktree is reported, nothing started" 'grep -q "T1: worktree .* is missing; not restoring" <<<"$out"'
mv "$T/moved-wt" "$WT"
reset_stubs
agent lead-T1 s1 123 busy
workspace_at ws_7 "$WT"
claude_in ws_7
out=$(restore)
check "restore (all tickets): collapses the Leads group" 'grep -qx "workspace group grp_1 update --collapse" "$STUB/cmux.log" && grep -q "leads group collapsed" <<<"$out"'
reset_stubs
workspace_at ws_7 "$WT"
claude_in ws_7
agent lead-T1 s1 123 busy
(cd "$R" && env -u TICKET_ORCHESTRATOR -u TICKET_ORCHESTRATOR_TERMINAL CMUX_TUI_TERMINAL_ID=term_5 ticket restore T1 >/dev/null 2>&1)
check "restore: run from the orchestrator's terminal, it remembers that workspace and terminal" '[ "$(cat "$TS/_orchestrator")" = ws_42 ] && [ "$(cat "$TS/_orchestrator_terminal")" = term_5 ]'
rm -f "$TS/_orchestrator" "$TS/_orchestrator_terminal"
reset_stubs
workspace_at ws_7 "$WT"
claude_in ws_7
agent lead-T1 s1 123 busy
out=$(cd "$R" && env -u TICKET_NO_WATCH ticket restore T1 2>&1)
check "restore: starts ticket watch in its own workspace when it is not running" 'grep -qx "workspace create --name ticket watch --cwd $R --json" "$STUB/cmux.log" && grep -q "^terminal term_[0-9]* send --text .*ticket watch --wait none$" "$STUB/cmux.log" && grep -q "started ticket watch in ws_" <<<"$out" && grep -q "^workspace group grp_1 add --workspace ws_[0-9]*$" "$STUB/cmux.log"'

## ensure_watch (run by launch and restore): one watch per repo, on this plugin's version
VERSION=$(jq -r .version "$PLUGIN/.claude-plugin/plugin.json")
with_watch() { # version ("" = none saved, as a watch from before 0.5.3), terminal; sets WPID
  WPID=$(fake_watch)
  echo "$WPID" >"$TS/_watch.pid"
  rm -f "$TS/_watch.info"
  [ -n "$1" ] && printf 'PID=%s\nVERSION=%s\nBIN=/x/ticket\nTERMINAL=%s\n' "$WPID" "$1" "$2" >"$TS/_watch.info"
  rm -f "$STUB/cmux.log"
}
restore_watch() { out=$(cd "$R" && env -u TICKET_NO_WATCH ticket restore T1 2>&1); }
alive() { kill -0 "$1" 2>/dev/null; }

with_watch "$VERSION" term_9
restore_watch
check "watch: one on this version is left alone" 'alive "$WPID" && ! grep -q "ticket watch" "$STUB/cmux.log" && ! grep -q "stopped ticket watch" <<<"$out"'
out=$(cd "$R" && ticket status)
check "status: shows the watch's pid and version" 'grep -qx "ticket watch: pid $WPID, version $VERSION" <<<"$out"'
stop_fake() { kill "$WPID" 2>/dev/null; pkill -P "$WPID" 2>/dev/null; return 0; }
stop_fake

with_watch 0.0.1 term_9
out=$(cd "$R" && ticket status)
check "status: flags a watch on an old version" 'grep -qx "ticket watch: pid $WPID, version 0.0.1 (watch on old version 0.0.1, run ticket restore)" <<<"$out"'
echo '{"pid": 4242}' >"$STUB/process.term_9"
kids=$(pgrep -P "$WPID")
restore_watch
check "watch: one on another version is stopped, with what ran under it" '! alive "$WPID" && [ -n "$kids" ] && ! alive "$kids" && grep -q "stopped ticket watch $WPID (plugin 0.0.1, this is $VERSION)" <<<"$out"'
check "watch: and started again from this version in the same terminal" 'grep -q "^terminal term_9 send --text .*/bin/ticket watch --wait none$" "$STUB/cmux.log" && ! grep -q "^workspace create" "$STUB/cmux.log" && grep -q "started ticket watch in term_9" <<<"$out"'

with_watch "" ""
out=$(cd "$R" && ticket status)
check "status: a watch that saved no version is flagged as old" 'grep -q "(watch on old version unknown, run ticket restore)" <<<"$out"'
printf 'PID=1\nVERSION=%s\nBIN=/x/ticket\nTERMINAL=term_9\n' "$VERSION" >"$TS/_watch.info"
out=$(cd "$R" && ticket status)
check "status: what an earlier watch saved does not count for the running one" 'grep -q "(watch on old version unknown, run ticket restore)" <<<"$out"'
jq -n --arg r "$R" '[{id: "ws_8", name: "ticket watch", cwd: $r}, {id: "ws_7", name: "T1 Demo", cwd: ($r + "/.claude/worktrees/T1")}]' >"$STUB/workspaces.json"
echo '[{"id": "term_8"}]' >"$STUB/terminals.ws_8"
echo '{"pid": 4243}' >"$STUB/process.term_8"
restore_watch
check "watch: one that saved no version (before 0.5.3) is restarted in its ticket watch workspace" '! alive "$WPID" && grep -q "^terminal term_8 send --text .*/bin/ticket watch --wait none$" "$STUB/cmux.log" && ! grep -q "^workspace create" "$STUB/cmux.log"'
workspace_at ws_7 "$WT"

with_watch 0.0.1 term_9
rm -f "$STUB/process.term_9"
restore_watch
check "watch: when its terminal is gone, the new one gets its own workspace" '! alive "$WPID" && grep -qx "workspace create --name ticket watch --cwd $R --json" "$STUB/cmux.log" && ! grep -q "^terminal term_9 send" "$STUB/cmux.log"'

sleep 60 >/dev/null 2>&1 &
other=$!
echo "$other" >"$TS/_watch.pid"
printf 'PID=%s\nVERSION=0.0.1\nBIN=/x/ticket\nTERMINAL=term_9\n' "$other" >"$TS/_watch.info"
echo '{"pid": 4242}' >"$STUB/process.term_9"
rm -f "$STUB/cmux.log"
restore_watch
check "watch: a saved pid that another process reuses is not killed, and a watch is started" 'alive "$other" && grep -qx "workspace create --name ticket watch --cwd $R --json" "$STUB/cmux.log" && ! grep -q "stopped ticket watch" <<<"$out"'
out=$(cd "$R" && ticket status)
check "status: and that pid is not taken for a watch" 'grep -qx "ticket watch: not running (ticket restore starts it)" <<<"$out"'
kill "$other" 2>/dev/null

rm -f "$TS/_watch.pid" "$TS/_watch.info"
(cd "$R" && CMUX_TUI_TERMINAL_ID=term_77 ticket watch --interval 30 >/dev/null 2>&1) &
wpid=$!
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -s "$TS/_watch.info" ] && break; sleep 0.1; done
real=$(cat "$TS/_watch.pid" 2>/dev/null)
check "watch: saves its pid, version, binary and terminal when it starts" 'grep -qx "PID=$real" "$TS/_watch.info" && grep -qx "VERSION=$VERSION" "$TS/_watch.info" && grep -qx "BIN=$PLUGIN/bin/ticket" "$TS/_watch.info" && grep -qx "TERMINAL=term_77" "$TS/_watch.info"'
[ -n "$real" ] && { pkill -P "$real" 2>/dev/null; kill "$real" 2>/dev/null; }
kill "$wpid" 2>/dev/null
wait "$wpid" 2>/dev/null
rm -f "$TS/_watch.pid" "$TS/_watch.info"

## close
close_repo() { # name: a repo with ticket T1 started and one commit on its branch; sets R, WT, TS
  R=$(new_repo "$1")
  (cd "$R" && ticket start T1 demo "Demo" >/dev/null)
  WT="$R/.claude/worktrees/T1"
  TS="$R/.claude/tickets"
  echo x >"$WT/work.txt"; git -C "$WT" add work.txt; git -C "$WT" commit -q -m work
  reset_stubs
}
close_repo close1
echo dirty >"$WT/dirty.txt"
out=$(cd "$R" && ticket close T1 2>&1)
check "close: refuses with uncommitted changes, even with --force" 'grep -q "has uncommitted changes" <<<"$out" && (cd "$R" && ! ticket close T1 --force >/dev/null 2>&1) && [ -d "$WT" ]'
rm "$WT/dirty.txt"
out=$(cd "$R" && ticket close T1 2>&1)
check "close: refuses an unmerged branch without --force" 'grep -q "feat/T1-demo is not merged into main and has no merged PR" <<<"$out" && [ -d "$WT" ] && [ -f "$TS/T1.env" ]'
out=$(cd "$R" && ticket close T1 --force 2>&1)
check "close --force: removes the worktree and the ticket state, keeps the branch" '[ ! -d "$WT" ] && [ ! -e "$TS/T1.env" ] && git -C "$R" show-ref -q --verify refs/heads/feat/T1-demo && grep -q "kept branch feat/T1-demo (not merged)" <<<"$out"'
check "close: the registry and the brief stay" '[ -f "$R/docs/decisions/T1.md" ] && [ -f "$R/docs/briefs/lead-T1.md" ]'

close_repo close2
git -C "$R" merge -q --no-edit feat/T1-demo
printf 'MODE=bg\nSESSION_ID=s1\n' >>"$TS/T1.env"
for f in heartbeat alert nudge restarts loop calls gone; do : >"$TS/T1.$f"; done
mkdir -p "$TS/T1.requests"
workspace_at ws_7 "$WT"
agent lead-T1 s1 123 busy running "" background
out=$(cd "$R" && ticket close T1 2>&1)
check "close (merged): closes the workspace" 'grep -qx "workspace ws_7 close" "$STUB/cmux.log"'
check "close (merged): stops and removes the background session" 'grep -q "^stop s1$" "$STUB/claude.log" && grep -q "^rm s1$" "$STUB/claude.log"'
check "close (merged): removes the worktree and deletes the merged branch" '[ ! -d "$WT" ] && ! git -C "$R" show-ref -q --verify refs/heads/feat/T1-demo && grep -q "deleted branch feat/T1-demo$" <<<"$out"'
check "close (merged): removes every state file of the ticket" '[ -z "$(ls "$TS" | grep "^T1\.")" ]'
check "close (merged): clears the lead's pill in the orchestrator's row" 'grep -qx "workspace ws_1 status clear lead-T1" "$STUB/cmux.log"'

close_repo close3
agent lead-T1 s1 123 busy running "" interactive
echo 1 >"$STUB/gh-merged"
out=$(cd "$R" && ticket close T1 2>&1)
check "close (squash-merged PR): deletes the branch because its PR was merged" 'grep -q "^pr list --head feat/T1-demo --state merged" "$STUB/gh.log" && grep -q "deleted branch feat/T1-demo (its PR was merged)" <<<"$out"'
check "close: an interactive session is not stopped" '! grep -q "^stop " "$STUB/claude.log"'
out=$(cd "$R" && ticket close T1 2>&1)
check "close: an unknown ticket" 'grep -q "no ticket T1" <<<"$out"'

## attach: the real claude, never cmux's wrapper
R=$(new_repo attach)
(cd "$R" && ticket start T1 demo "Demo" >/dev/null)
mkdir -p "$T/shims" "$T/wrap" "$T/real"
printf '#!/bin/sh\necho "shim $*" >>"$STUB/shim.log"\n' >"$T/shims/claude" # caught by its folder alone
printf '#!/bin/sh\nexec cmux agent claude-wrapper "$@"\n' >"$T/wrap/claude"
printf '#!/bin/sh\necho "real $*" >>"$STUB/real.log"\n[ "$1" = agents ] && cat "$STUB/agents.json"\nexit 0\n' >"$T/real/claude"
chmod +x "$T/shims/claude" "$T/wrap/claude" "$T/real/claude"
reset_stubs; rm -f "$STUB/shim.log" "$STUB/real.log"
agent lead-T1 s1 123 busy
out=$(cd "$R" && env -u CLAUDE_BIN PATH="$T/shims:$T/wrap:$T/real:$PATH" CMUX_TUI_AGENT_SHIMS="$T/shims" ticket attach T1 2>&1)
check "attach: skips cmux's shim and any claude-wrapper script, and attaches with the real claude" 'grep -qx "real attach lead-T1" "$STUB/real.log" && [ ! -e "$STUB/shim.log" ]'
agent lead-T1 s1 "" idle
out=$(cd "$R" && TICKET_ATTACH_WAIT=1 ticket attach T1 2>&1); rc=$?
check "attach: a lead that is not running is reported, not waited on forever" '[ $rc -ne 0 ] && grep -q "lead-T1 is not running; nothing to attach to" <<<"$out"'

## usage
out=$(ticket help 2>&1)
check "help: prints the usage" 'grep -q "^Usage:" <<<"$out"'
out=$(cd "$R" && ticket frobnicate 2>&1); rc=$?
check "an unknown subcommand prints the usage and fails" '[ $rc -ne 0 ] && grep -q "^Usage:" <<<"$out"'

finish
