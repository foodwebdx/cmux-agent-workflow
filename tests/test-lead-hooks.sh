#!/usr/bin/env bash
# lead-questions.sh and lead-sidebar.sh: they act only in the ticket's lead (its session id, in its worktree);
# questions and permission requests go to the orchestrator; heartbeat, loop detector and subagent log lines.
. "$(dirname "$0")/lib.sh"
export CLAUDE_PLUGIN_ROOT="$PLUGIN" TICKET_BASE=main TICKET_NO_WATCH=1 TICKET_ORCHESTRATOR=ws_1 TICKET_ORCHESTRATOR_TERMINAL=term_1

R=$(new_repo repo)
(cd "$R" && ticket start T1 demo "Demo ticket" >/dev/null && ticket start T2 other "Other ticket" >/dev/null) || { echo "ticket start failed"; exit 1; }
WT="$R/.claude/worktrees/T1"
LEAD=aaaaaaaa-1111-2222-3333-444444444444
LEAD2=bbbbbbbb-1111-2222-3333-444444444444
ORCH=cccccccc-1111-2222-3333-444444444444
printf 'MODE=bg\nSESSION_ID=%s\n' "$LEAD" >>"$R/.claude/tickets/T1.env"
printf 'MODE=bg\nSESSION_ID=%s\n' "$LEAD2" >>"$R/.claude/tickets/T2.env"
TS="$R/.claude/tickets"
REQ="$TS/T1.requests"

hook_input() { # event, session id, cwd, [extra json object]
  local x=${4:-}
  [ -n "$x" ] || x='{}'
  jq -cn --arg e "$1" --arg s "$2" --arg c "$3" --argjson x "$x" '{hook_event_name: $e, session_id: $s, cwd: $c} + $x'
}
run_hook() { printf '%s' "$2" | bash "$PLUGIN/hooks/scripts/$1"; } # script, input
reset() { rm -f "$TS/T1.heartbeat" "$TS/T1.calls" "$TS/T1.loop"; rm -rf "$REQ"; rm -f "$STUB"/*.log; }
ASK='{"tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"Which one?","options":[{"label":"A","description":"first"}]}]}}'
PERM='{"tool_name":"mcp__x__editJiraIssue","tool_input":{"issue":"X-1"}}'
TOOL='{"tool_name":"Bash","tool_input":{"command":"ls"}}'
post() { run_hook lead-sidebar.sh "$(hook_input PostToolUse "$LEAD" "$WT" "$1")" >/dev/null; } # tool json
bash_call() { jq -cn --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}'; }

## The lead itself
reset
post "$TOOL"
check "lead: PostToolUse writes the heartbeat" 'grep -q "^[0-9]* PostToolUse$" "$TS/T1.heartbeat"'
run_hook lead-sidebar.sh "$(hook_input PostToolUse "$LEAD" "$WT/sub/dir" "$TOOL")" >/dev/null
check "lead: also from a subfolder of the worktree" '[ "$(wc -l <"$TS/T1.calls")" -eq 2 ]'
out=$(run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$WT" "$ASK")")
check "lead: AskUserQuestion is denied" '[ "$(jq -r .hookSpecificOutput.permissionDecision <<<"$out")" = deny ]'
check "lead: the question and its options reach the orchestrator" 'grep -q "agent message term_1 --from lead-T1" "$STUB/cmux.log" && grep -q "Which one?" "$STUB/cmux.log" && grep -q "A: first" "$STUB/cmux.log"'
check "lead: the pill shows the question" 'grep -qx "status set lead-T1 T1 · question --target ws_1 --state waiting --keep" "$STUB/cmux.log"'
out=$(TICKET_PERMISSION_WAIT=2 run_hook lead-questions.sh "$(hook_input PermissionRequest "$LEAD" "$WT" "$PERM")")
check "lead: PermissionRequest reaches the orchestrator (pill + message)" 'grep -q "^status set lead-T1 T1 · permission [0-9]* --target ws_1 --state waiting --keep$" "$STUB/cmux.log" && grep -q "asks permission" "$STUB/cmux.log"'
check "lead: an unanswered PermissionRequest is denied and its request removed" '[ "$(jq -r .hookSpecificOutput.decision.behavior <<<"$out")" = deny ] && [ -z "$(ls "$REQ")" ]'
check "lead: the timeout shows on the pill" 'grep -q "permission timed out" "$STUB/cmux.log"'
check "lead: a timed-out request turns the pill to error and keeps it" 'grep -qx "status set lead-T1 T1 · permission timed out --target ws_1 --state error --keep" "$STUB/cmux.log"'
echo "LEAD_PID=4242" >>"$TS/T1.env"; rm -f "$STUB/cmux.log"
run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$WT" "$ASK")" >/dev/null
check "lead: with LEAD_PID saved, the question pill is tied to the lead's pid" 'grep -qx "status set lead-T1 T1 · question --target ws_1 --state waiting --pid 4242" "$STUB/cmux.log"'
drop_state "$TS/T1.env" LEAD_PID
check "lead: with no lead workspace found, no attention mark is attempted" '! grep -q "^attention" "$STUB/cmux.log"'
rm -f "$STUB/cmux.log"
jq -n --arg d "$WT" '[{id: "ws_7", cwd: $d, panes: [{id: "pane_7", tabs: [{id: "tab_7"}]}]}]' >"$STUB/workspaces.json"
out=$(TICKET_PERMISSION_WAIT=2 run_hook lead-questions.sh "$(hook_input PermissionRequest "$LEAD" "$WT" "$PERM")")
check "lead: a waiting PermissionRequest marks the lead's tab as needing the owner, then clears it" 'grep -q "^attention request --tab tab_7 --reason lead-T1 waits on a permission (request [0-9]*, mcp__x__editJiraIssue); answer through the orchestrator$" "$STUB/cmux.log" && [ "$(grep -n "^attention clear --tab tab_7$" "$STUB/cmux.log" | cut -d: -f1)" -gt "$(grep -n "^attention request" "$STUB/cmux.log" | cut -d: -f1)" ]'
check "lead: with no orchestrator terminal known, the message is skipped and the notification still goes" 'out2=$(TICKET_ORCHESTRATOR_TERMINAL= run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$WT" "$ASK")"); [ "$(grep -c "^agent message" "$STUB/cmux.log")" -eq 1 ] && grep -c "^notify --workspace ws_1" "$STUB/cmux.log" | grep -qx 2'
rm -f "$STUB/workspaces.json"

start_request() { # starts a waiting PermissionRequest hook in the background; sets BG, HPID (hook pid) and RID
  ( TICKET_PERMISSION_WAIT=30 run_hook lead-questions.sh "$(hook_input PermissionRequest "$LEAD" "$WT" "$PERM")" >"$T/perm.out" ) &
  BG=$!
  for _ in $(seq 1 25); do ls "$REQ/"*.json >/dev/null 2>&1 && break; sleep 0.2; done
  RID=$(basename "$(ls "$REQ/"*.json | head -n 1)" .json)
  HPID=$(jq -r .pid "$REQ/$RID.json")
}
gone_within() { # pid, seconds
  local n
  for n in $(seq 1 $(($2 * 5))); do kill -0 "$1" 2>/dev/null || return 0; sleep 0.2; done
  return 1
}

reset
start_request
check "lead: a request lists tool, input and the hook's pid in ticket pending" '(cd "$R" && ticket pending) | grep -q "^T1  $RID  mcp__x__editJiraIssue"'
(cd "$R" && ticket approve T1 "$RID" yes >/dev/null)
wait $BG
check "lead: ticket approve yes allows the call" '[ "$(jq -r .hookSpecificOutput.decision.behavior "$T/perm.out")" = allow ] && [ -z "$(ls "$REQ")" ]'
reset
start_request
(cd "$R" && ticket approve T1 "$RID" no >/dev/null)
wait $BG
check "lead: ticket approve no denies it" '[ "$(jq -r .hookSpecificOutput.decision.behavior "$T/perm.out")" = deny ]'

## A request answered on the lead's own screen leaves nothing behind
# "Yes" on screen: the hook is not signalled; the call runs and PostToolUse carries the same tool and input.
reset
start_request
run_hook lead-sidebar.sh "$(hook_input PostToolUse "$ORCH" "$WT" "$PERM")" >/dev/null
sleep 2.5
check "yes on screen: the orchestrator's identical call does not resolve the lead's request" '[ -e "$REQ/$RID.json" ] && kill -0 $HPID'
post '{"tool_name":"mcp__x__editJiraIssue","tool_input":{"issue":"X-2"}}'
sleep 2.5
check "yes on screen: a different call does not resolve it" '[ -e "$REQ/$RID.json" ]'
post "$PERM"
gone_within $HPID 5; wait $BG
check "yes on screen: the same call in the lead's PostToolUse ends the hook" '! kill -0 $HPID 2>/dev/null'
check "yes on screen: no request file left, no hook output" '[ -z "$(ls "$REQ")" ] && [ ! -s "$T/perm.out" ]'
check "yes on screen: pill back to working, orchestrator told" 'grep -q "^status set lead-T1 T1 · working --target ws_1 --state busy" "$STUB/cmux.log" && grep -q "answered on the lead.s own screen" "$STUB/cmux.log"'

# "No" or Esc on screen: Claude Code sends the hook SIGTERM (checked on 2.1.347).
reset
start_request
kill -TERM $HPID
gone_within $HPID 2; wait $BG
check "no/esc on screen: SIGTERM ends the hook within 2 s" '! kill -0 $HPID 2>/dev/null'
check "no/esc on screen: no request file left, pill back to working" '[ -z "$(ls "$REQ")" ] && grep -q "^status set lead-T1 T1 · working --target ws_1 --state busy" "$STUB/cmux.log"'

# A hook that died without cleaning up (SIGKILL): ticket pending, approve and watch drop its request.
reset
mkdir -p "$REQ"
sleep 0.1 & dead=$!; wait $dead
printf '{"id":"123","pid":%s,"tool":"Bash","input":{"command":"x"}}\n' "$dead" >"$REQ/123.json"
printf '{"id":"456","pid":%s,"tool":"Bash","input":{"command":"y"}}\n' "$$" >"$REQ/456.json"
out=$(cd "$R" && ticket pending)
check "dead hook: ticket pending drops its request and keeps the live one" '[ ! -e "$REQ/123.json" ] && [ -e "$REQ/456.json" ] && ! grep -q 123 <<<"$out" && grep -q 456 <<<"$out"'
check "dead hook: the lead's pill goes back to its phase" 'grep -q "^status set lead-T1 T1 · starting --target ws_1 --state busy" "$STUB/cmux.log"'
printf '{"id":"789","pid":%s,"tool":"Bash","input":{"command":"x"}}\n' "$dead" >"$REQ/789.json"
check "dead hook: ticket approve refuses it" '! (cd "$R" && ticket approve T1 789 no >/dev/null 2>&1) && [ ! -e "$REQ/789.decision" ]'
printf '{"id":"790","pid":%s,"tool":"Bash","input":{"command":"x"}}\n' "$dead" >"$REQ/790.json"
(cd "$R" && ticket watch --once >/dev/null 2>&1)
check "dead hook: ticket watch drops it too" '[ ! -e "$REQ/790.json" ] && [ -e "$REQ/456.json" ]'

## Other sessions in the lead's worktree do nothing
for who in orchestrator:$ORCH "no session id": "T2's lead":$LEAD2; do
  name=${who%%:*} sid=${who#*:}
  reset
  run_hook lead-sidebar.sh "$(hook_input PostToolUse "$sid" "$WT" "$TOOL")" >/dev/null
  run_hook lead-sidebar.sh "$(hook_input SubagentStart "$sid" "$WT" '{"agent_type":"verifier"}')" >/dev/null
  out=$(run_hook lead-questions.sh "$(hook_input PreToolUse "$sid" "$WT" "$ASK")")
  out2=$(TICKET_PERMISSION_WAIT=2 run_hook lead-questions.sh "$(hook_input PermissionRequest "$sid" "$WT" "$PERM")")
  check "$name in T1's worktree: no heartbeat, no loop record" '[ ! -e "$TS/T1.heartbeat" ] && [ ! -e "$TS/T1.calls" ]'
  check "$name in T1's worktree: no hook output (Claude Code decides as usual)" '[ -z "$out" ] && [ -z "$out2" ]'
  check "$name in T1's worktree: no request, no cmux call" '[ ! -e "$REQ" ] && [ ! -s "$STUB/cmux.log" ]'
done

reset
out=$(run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$R" "$ASK")")
run_hook lead-sidebar.sh "$(hook_input PostToolUse "$LEAD" "$R" "$TOOL")" >/dev/null
check "the lead's session outside any worktree: hooks do nothing" '[ -z "$out" ] && [ ! -e "$TS/T1.heartbeat" ] && [ ! -s "$STUB/cmux.log" ]'
reset
out=$(run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$R/.claude/worktrees/T9" "$ASK")")
check "a worktree with no ticket state: hooks do nothing" '[ -z "$out" ] && [ ! -s "$STUB/cmux.log" ]'

# A ticket with no SESSION_ID saved (launched before 0.4.2): nobody acts there until ticket watch records it.
reset
drop_state "$TS/T1.env" SESSION_ID
post "$TOOL"
out=$(run_hook lead-questions.sh "$(hook_input PreToolUse "$LEAD" "$WT" "$ASK")")
check "no SESSION_ID saved: hooks do nothing, even for the old lead id" '[ ! -e "$TS/T1.heartbeat" ] && [ -z "$out" ] && [ ! -s "$STUB/cmux.log" ]'
agent lead-T1 "$LEAD" 999 busy
(cd "$R" && ticket watch --once >/dev/null 2>&1)
check "ticket watch records the missing SESSION_ID from claude agents" '[ "$(sed -n "s/^SESSION_ID=//p" "$TS/T1.env")" = "$LEAD" ]'
rm -f "$STUB/agents.json" "$TS/T1.alert" "$TS/T1.gone"

## Heartbeat events
reset
run_hook lead-sidebar.sh "$(hook_input StopFailure "$LEAD" "$WT" '{"error":"rate_limit"}')" >/dev/null
check "heartbeat: a rate limit is written as ratelimit" 'grep -q "^[0-9]* ratelimit$" "$TS/T1.heartbeat"'
run_hook lead-sidebar.sh "$(hook_input StopFailure "$LEAD" "$WT" '{"error":"server_error"}')" >/dev/null
check "heartbeat: another failure is written with its error" 'grep -q "^[0-9]* failure server_error$" "$TS/T1.heartbeat"'
run_hook lead-sidebar.sh "$(hook_input Notification "$LEAD" "$WT" '{"notification_type":"idle_prompt"}')" >/dev/null
check "heartbeat: a notification is written with its type" 'grep -q "^[0-9]* notification idle_prompt$" "$TS/T1.heartbeat"'
run_hook lead-sidebar.sh "$(hook_input SessionStart "$LEAD" "$WT")" >/dev/null
check "heartbeat: other events are written by name" 'grep -q "^[0-9]* SessionStart$" "$TS/T1.heartbeat"'

## Subagent lines in the sidebar (need the lead's workspace)
reset
workspace_at ws_7 "$WT"
run_hook lead-sidebar.sh "$(hook_input SubagentStart "$LEAD" "$WT" '{"agent_type":"verifier"}')" >/dev/null
check "sidebar: a subagent start is logged in the lead's workspace only" 'grep -qx "workspace ws_7 log append --level info --source lead-T1 -- verifier started" "$STUB/cmux.log" && ! grep -q "workspace ws_1 log" "$STUB/cmux.log"'
run_hook lead-sidebar.sh "$(hook_input SubagentStop "$LEAD" "$WT" '{"agent_type":"verifier"}')" >/dev/null
check "sidebar: a subagent finish is logged and mirrored to the orchestrator" 'grep -qx "workspace ws_7 log append --level success --source lead-T1 -- verifier finished" "$STUB/cmux.log" && grep -qx "workspace ws_1 log append --level success --source lead-T1 -- verifier finished" "$STUB/cmux.log"'
run_hook lead-sidebar.sh "$(hook_input StopFailure "$LEAD" "$WT" '{"error":"server_error"}')" >/dev/null
check "sidebar: a failure is logged as an error" 'grep -q "level error --source lead-T1 -- stopped: server_error" "$STUB/cmux.log"'
rm -f "$STUB/workspaces.json"

## Loop detector: the same call 5 times among the last 8
reset
for i in 1 2 3 4; do post "$(bash_call "make test")"; done
check "loop: 4 identical calls are not a loop" '[ ! -e "$TS/T1.loop" ]'
post "$(bash_call "make test")"
check "loop: the 5th identical call marks a loop with the call" 'grep -q "Bash 5/8: make test$" "$TS/T1.loop"'
post "$(bash_call "git status")"
check "loop: a different call clears the mark" '[ ! -e "$TS/T1.loop" ]'
check "loop: only the last 8 calls are kept" '[ "$(wc -l <"$TS/T1.calls")" -eq 6 ] && for i in 1 2 3; do post "$(bash_call "ls $i")"; done && [ "$(wc -l <"$TS/T1.calls")" -eq 8 ]'
reset
for i in 1 2 3 4 5 6 7 8; do post '{"tool_name":"TaskOutput","tool_input":{"id":"x"}}'; done
check "loop: polling tools are left out" '[ ! -e "$TS/T1.loop" ] && [ ! -e "$TS/T1.calls" ]'
reset
for c in a b a c a d a; do post "$(bash_call "echo $c")"; done
check "loop: 4 identical among 7 interleaved calls is not a loop" '[ ! -e "$TS/T1.loop" ]'
post "$(bash_call "echo a")"
check "loop: 5 identical among 8 interleaved calls is a loop" '[ -e "$TS/T1.loop" ]'

finish
