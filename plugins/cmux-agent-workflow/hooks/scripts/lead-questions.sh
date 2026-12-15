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
event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty')
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

tell_orchestrator() { # title, body
  [ -n "$orch" ] || return 0
  "$cmux" agent message "$orch" --from "lead-$key" -- "$2" >/dev/null 2>&1 || true
  "$cmux" notify --workspace "$orch" --title "$1" --body "$(printf '%s' "$2" | head -c 180)" >/dev/null 2>&1 || true
}

pill() { # text, [color]
  [ -n "$orch" ] || return 0
  "$cmux" set-status "lead-$key" "$key · $1" --workspace "$orch" ${2:+--color "$2"} >/dev/null 2>&1 || true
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
  pill "question" "#ff9500"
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
  printf '%s' "$input" | jq -c --arg id "$id" '{id: $id, tool: .tool_name, input: .tool_input}' >"$dir/$id.json"
  tell_orchestrator "lead-$key needs a permission" "lead-$key asks permission (request $id):
tool: $tool
$what
Ask the owner. Then run: ticket approve $key $id yes   (or: no)"
  pill "permission $id" "#ff9500"
  wait=${TICKET_PERMISSION_WAIT:-590}
  waited=0
  while [ $waited -lt "$wait" ]; do
    if [ -f "$dir/$id.decision" ]; then
      answer=$(head -n 1 "$dir/$id.decision")
      rm -f "$dir/$id.json" "$dir/$id.decision"
      pill "working"
      if [ "$answer" = yes ]; then
        jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "allow"}}}'
      else
        jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny",
          message: "The owner said no, through the orchestrator. Do not retry this; ask the orchestrator what to do instead."}}}'
      fi
      exit 0
    fi
    sleep 2
    waited=$((waited + 2))
  done
  rm -f "$dir/$id.json"
  pill "permission timed out" "#ff9500"
  jq -cn '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny",
    message: "No answer from the owner within 10 minutes. Send the orchestrator your question with SendMessage and keep working on something else."}}}'
  exit 0
fi
exit 0
