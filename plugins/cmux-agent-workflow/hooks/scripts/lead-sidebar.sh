#!/usr/bin/env bash
# Lead hooks: keep a heartbeat for `ticket watch` and show subagent activity in the lead's cmux sidebar.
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

event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty')
now=$(date +%s)
case $event in
  StopFailure)
    err=$(printf '%s' "$input" | jq -r '.error // "error"')
    [ "$err" = rate_limit ] && echo "$now ratelimit" >"$state/$key.heartbeat" || echo "$now failure $err" >"$state/$key.heartbeat" ;;
  Notification)
    echo "$now notification $(printf '%s' "$input" | jq -r '.notification_type // ""')" >"$state/$key.heartbeat" ;;
  *) echo "$now $event" >"$state/$key.heartbeat" ;;
esac

# A permission request the owner answered "Yes" to on the lead's own screen: the call ran, so tell the hook that waits
# for it (lead-questions.sh) to stop waiting.
if [ "$event" = PostToolUse ]; then
  for r in "$state/$key.requests"/*.json; do
    [ -e "$r" ] || continue
    printf '%s' "$input" | jq -e --slurpfile r "$r" '$r[0].tool == .tool_name and $r[0].input == .tool_input' >/dev/null &&
      touch "${r%.json}.resolved"
  done
fi

# Loop check: the same tool call (name and input) 5 or more times among the last 8 calls marks the lead as looping.
# Polling tools repeat by design and are left out.
if [ "$event" = PostToolUse ]; then
  tool=$(printf '%s' "$input" | jq -r '.tool_name // ""')
  case $tool in
    TaskOutput | BashOutput | Monitor | ListAgents | TaskList | TaskGet | Sleep) ;;
    *)
      sig=$(printf '%s' "$input" | jq -c '[.tool_name, .tool_input]' | shasum | cut -c1-16)
      calls="$state/$key.calls"
      { tail -n 7 "$calls" 2>/dev/null; echo "$sig"; } >"$calls.tmp" && mv "$calls.tmp" "$calls"
      same=$(grep -cx "$sig" "$calls")
      if [ "$same" -ge 5 ]; then
        what=$(printf '%s' "$input" | jq -r '.tool_input | (.command // .file_path // .pattern // tostring) | .[0:120]')
        echo "$now $tool $same/8: $what" >"$state/$key.loop"
      elif [ "$same" -le 2 ]; then
        rm -f "$state/$key.loop"
      fi ;;
  esac
fi

ticket="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}/bin/ticket"
agent=$(printf '%s' "$input" | jq -r '.agent_type // ""')
cd "$cwd" 2>/dev/null || exit 0
case $event in
  SubagentStart)
    [ -n "$agent" ] && "$ticket" sidebar log --lead-only "$agent started" >/dev/null 2>&1 ;;
  SubagentStop)
    [ -n "$agent" ] && "$ticket" sidebar log --level success "$agent finished" >/dev/null 2>&1 ;;
  StopFailure)
    "$ticket" sidebar log --level error "stopped: $(printf '%s' "$input" | jq -r '.error // "error"')" >/dev/null 2>&1 ;;
esac
exit 0
