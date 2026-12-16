#!/usr/bin/env bash
# Lead hooks: the owner only talks to the orchestrator, so a lead's questions and permission prompts go there.
# - PreToolUse on AskUserQuestion: forward the questions to the orchestrator and tell the lead to wait for the answer.
# - PermissionRequest: send the request to the orchestrator and wait for `ticket approve <KEY> <id> yes|no`.
# Acts only in the ticket's lead: the hook's session id must match the SESSION_ID that `ticket launch` saved in
# <repo>/.claude/tickets/<KEY>.env, and its directory must be the ticket worktree (<repo>/.claude/worktrees/<KEY>).
# Source: author's own. See docs/sources.md.
input=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
case $cwd in */.claude/worktrees/*) ;; *) exit 0 ;; esac
root=${cwd%%/.claude/worktrees/*}
key=${cwd#"$root"/.claude/worktrees/}
key=${key%%/*}
state="$root/.claude/tickets"
# Only the lead itself: another session (the orchestrator inspecting the worktree, a manual claude) has a different id.
sid=$(printf '%s' "$input" | jq -r '.session_id // empty')
lead=$(sed -n 's/^SESSION_ID=//p' "$state/$key.env" 2>/dev/null)
[ -n "$sid" ] && [ "$sid" = "$lead" ] || exit 0

cmux=${CMUX_BIN:-cmux}
orch=${TICKET_ORCHESTRATOR:-}
[ -n "$orch" ] || orch=$(cat "$state/_orchestrator" 2>/dev/null)
orch_term=${TICKET_ORCHESTRATOR_TERMINAL:-}
[ -n "$orch_term" ] || orch_term=$(cat "$state/_orchestrator_terminal" 2>/dev/null)
event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty')
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

tell_orchestrator() { # title, body
  [ -n "$orch_term" ] && { "$cmux" agent message "$orch_term" --from "lead-$key" -- "$2" >/dev/null 2>&1 || true; }
  [ -n "$orch" ] || return 0
  "$cmux" notify --workspace "$orch" --title "$1" --body "$(printf '%s' "$2" | head -c 180)" >/dev/null 2>&1 || true
}

# The lead's pill in the orchestrator's row. Its cmux state sets the colour; while the lead is alive it is tied to the
# lead's pid (LEAD_PID, saved by ticket), so it goes if the lead dies.
pill() { # text, state
  [ -n "$orch" ] || return 0
  local pid life
  pid=$(sed -n 's/^LEAD_PID=//p' "$state/$key.env" 2>/dev/null)
  [ "$2" = error ] && pid=""
  if [ -n "$pid" ]; then life="--pid $pid"; else life="--keep"; fi
  # shellcheck disable=SC2086 # life is two words on purpose
  "$cmux" status set "lead-$key" "$key · $1" --target "$orch" --state "$2" $life >/dev/null 2>&1 || true
}

# The lead's tab in its own workspace, marked in cmux as needing the owner while a permission request waits.
lead_tab() {
  "$cmux" workspace list --cwd "$root/.claude/worktrees/$key" --tree --json 2>/dev/null |
    jq -r '[.[0].panes[]?.tabs[]?.id][0] // empty' 2>/dev/null
}
attention() { # request <reason> | clear
  [ -n "${tab:-}" ] || return 0
  if [ "$1" = request ]; then
    "$cmux" attention request --tab "$tab" --reason "$2" >/dev/null 2>&1 || true
  else
    "$cmux" attention clear --tab "$tab" >/dev/null 2>&1 || true
  fi
}

if [ "$event" = PreToolUse ] && [ "$tool" = AskUserQuestion ]; then
  questions=$(printf '%s' "$input" | jq -r '
    [.tool_input.questions[]? |
      "- " + (.question // "") + "\n" +
      ([.options[]? | "    · " + (.label // "") + (if .description then ": " + .description else "" end)] | join("\n"))
    ] | join("\n")')
  tell_orchestrator "lead-$key has a question" "lead-$key asks the owner (it tried AskUserQuestion):
$questions
Answer lead-$key with SendMessage."
  pill "question" waiting
  jq -cn '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny",
    permissionDecisionReason: "The owner only talks to the orchestrator. Your questions were forwarded to it; it will answer you with SendMessage. Do not ask again here. Keep working on whatever does not depend on the answer."}}'
  exit 0
fi

if [ "$event" = PermissionRequest ]; then
  id=$(date +%s)$RANDOM
  dir="$state/$key.requests"
  mkdir -p "$dir"
  what=$(printf '%s' "$input" | jq -r '
    .tool_input as $i |
    if $i.command then $i.command
    elif $i.file_path then $i.file_path
    else ($i | tostring | .[0:300]) end')
  # pid: `ticket pending` and `ticket watch` drop a request whose hook is gone.
  printf '%s' "$input" | jq -c --arg id "$id" --argjson pid $$ '{id: $id, pid: $pid, tool: .tool_name, input: .tool_input}' >"$dir/$id.json"
  # Answered on the lead's own screen: "No" or Esc stops this hook (SIGTERM); "Yes" lets it run on, and lead-sidebar.sh
  # marks the request resolved when the same call shows up in PostToolUse. Either way, no request or pill is left behind.
  answered_elsewhere() {
    rm -f "$dir/$id.json" "$dir/$id.decision" "$dir/$id.resolved"
    attention clear
    pill "working" busy
    tell_orchestrator "lead-$key: request $id answered" "lead-$key: permission request $id was answered on the lead's own screen. Nothing to do; do not run ticket approve for it."
    exit 0
  }
  trap answered_elsewhere TERM INT HUP
  tell_orchestrator "lead-$key needs a permission" "lead-$key asks permission (request $id):
tool: $tool
$what
Ask the owner. Then run: ticket approve $key $id yes   (or: no)"
  pill "permission $id" waiting
  tab=$(lead_tab)
  attention request "lead-$key waits on a permission (request $id, $tool); answer through the orchestrator"
  wait=${TICKET_PERMISSION_WAIT:-590}
  waited=0
  while [ $waited -lt "$wait" ]; do
    if [ -f "$dir/$id.decision" ]; then
      answer=$(head -n 1 "$dir/$id.decision")
      trap - TERM INT HUP
      rm -f "$dir/$id.json" "$dir/$id.decision"
      attention clear
      pill "working" busy
      if [ "$answer" = yes ]; then
        jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "allow"}}}'
      else
        jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny",
          message: "The owner said no, through the orchestrator. Do not retry this; ask the orchestrator what to do instead."}}}'
      fi
      exit 0
    fi
    [ -f "$dir/$id.resolved" ] && answered_elsewhere
    sleep 2 >/dev/null 2>&1 & wait $! # wait, unlike a plain sleep, lets the trap run as soon as the signal arrives
    waited=$((waited + 2))
  done
  trap - TERM INT HUP
  rm -f "$dir/$id.json"
  attention clear
  pill "permission timed out" error
  jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny",
    message: "No answer from the owner within 10 minutes. Send the orchestrator your question with SendMessage and keep working on something else."}}}'
  exit 0
fi
exit 0
