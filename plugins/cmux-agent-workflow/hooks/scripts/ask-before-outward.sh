#!/usr/bin/env bash
# PreToolUse hook: make Claude Code ask the owner before any action that leaves the machine.
# Bash: git push, gh pr create/merge/ready/edit/close/reopen, git tag (creating), gh release (writing).
# MCP tools: hooks.json only routes chat sends, ticket writes and publishing here, so every MCP call asks.
# Source: author's own. See docs/sources.md.

ask() {
  local reason=$1
  if command -v jq >/dev/null 2>&1; then
    jq -cn --arg r "$reason" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
  else
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "Outward action: confirm it yourself."
  fi
  exit 0
}

input=$(cat)
command -v jq >/dev/null 2>&1 || ask "jq is missing, so this action could not be checked. Confirm it yourself."
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

if [ "$tool" != "Bash" ]; then
  [ -n "$tool" ] && ask "Outward action ($tool). Only the owner approves this."
  exit 0
fi

cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
[ -z "$cmd" ] && exit 0

# Start of a command: line start, or after ; & | ( ` $( && ||
S='(^|[;&|(`]|\$\()[[:space:]]*'
GIT="${S}(sudo[[:space:]]+)?git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)*[[:space:]]+"
GH="${S}gh[[:space:]]+"
# End of a word: whitespace, a command separator, a closing ) or `, or end of line.
E='([[:space:];&|)`]|$)'

has() { printf '%s\n' "$cmd" | grep -Eq "$1"; }

if has "${GIT}push${E}"; then
  ask "git push sends commits or tags to the remote. Only the owner approves this."
fi
if has "${GH}pr[[:space:]]+(create|merge|ready|edit|close|reopen)${E}"; then
  ask "This changes a pull request on GitHub. Only the owner approves this."
fi
if has "${GH}release[[:space:]]+(create|edit|delete|upload)${E}"; then
  ask "This changes a GitHub release. Only the owner approves this."
fi
# A "yes" to a lead's permission request: the owner confirms it here, in the orchestrator's own prompt.
if has "${S}([^[:space:]]*/)?ticket[[:space:]]+approve[[:space:]]+[^[:space:]]+[[:space:]]+[^[:space:]]+[[:space:]]+yes${E}"; then
  ask "This approves a lead's permission request. Only the owner approves this."
fi
# git tag creates a tag unless it only lists (-l/--list, -n, --contains, no arguments).
if has "${GIT}tag${E}"; then
  if ! has "${GIT}tag[[:space:]]*($|[;&|)]|(-l|--list|-n[0-9]*|--contains|--merged|--no-merged|--points-at|--sort)([[:space:]=]|$))"; then
    ask "git tag creates or deletes a tag. Only the owner approves this."
  fi
fi
exit 0
