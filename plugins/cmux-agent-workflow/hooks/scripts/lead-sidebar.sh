#!/usr/bin/env bash
# Lead hooks: keep a heartbeat for `ticket watch` and show subagent activity in the lead's cmux sidebar.
# Acts only in sessions whose directory is a ticket worktree (<repo>/.claude/worktrees/<KEY>) started with `ticket start`.
# Source: author's own. See docs/sources.md.
input=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
case $cwd in */.claude/worktrees/*) ;; *) exit 0 ;; esac
root=${cwd%%/.claude/worktrees/*}
key=${cwd#"$root"/.claude/worktrees/}
key=${key%%/*}
state="$root/.claude/tickets"
[ -f "$state/$key.env" ] || exit 0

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
