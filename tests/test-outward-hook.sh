#!/usr/bin/env bash
# ask-before-outward.sh: commands and MCP tools that leave the machine make Claude Code ask; everything else passes
# without a decision, so the normal permission rules apply.
. "$(dirname "$0")/lib.sh"
HOOK="$PLUGIN/hooks/scripts/ask-before-outward.sh"

decide() { # tool json -> "ask" or "pass" (or the raw output when it is something else)
  local out
  out=$(printf '%s' "$1" | bash "$HOOK")
  if [ -z "$out" ]; then echo pass
  elif [ "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null)" = ask ]; then echo ask
  else echo "$out"; fi
}
bash_cmd() { jq -cn --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}'; }
expect() { # ask|pass, command
  local got
  got=$(decide "$(bash_cmd "$2")")
  if [ "$got" = "$1" ]; then ok "$1: $2"; else ko "$1: $2 (got: $got)"; fi
}

## Asks
expect ask 'git push'
expect ask 'git push origin feat/x'
expect ask 'git push --tags'
expect ask 'cd repo && git push'
expect ask 'git status; git push'
expect ask 'git -C ../repo push origin main'
expect ask 'sudo git push'
expect ask 'echo $(git push)'
expect ask 'x=`git push`'
expect ask 'true || git push'
expect ask "git add a.txt
git push"
expect ask 'gh pr create --fill'
expect ask 'gh pr merge 12 --squash'
expect ask 'gh pr ready 12'
expect ask 'gh pr edit 12 --title x'
expect ask 'gh pr close 12'
expect ask 'gh pr reopen 12'
expect ask 'gh pr comment 12 -b "looks good"'
expect ask 'gh pr review 12 --approve'
expect ask 'gh issue create -t x -b y'
expect ask 'gh issue comment 3 -b x'
expect ask 'gh issue edit 3 --add-label bug'
expect ask 'gh issue close 3'
expect ask 'gh issue reopen 3'
expect ask 'gh issue delete 3'
expect ask 'gh issue lock 3'
expect ask 'gh issue transfer 3 other/repo'
expect ask 'gh gist create notes.md'
expect ask 'gh gist edit abc'
expect ask 'gh gist delete abc'
expect ask 'gh api -X POST repos/o/r/issues'
expect ask 'gh api --method PATCH repos/o/r'
expect ask 'gh api --method=DELETE repos/o/r/git/refs/tags/v1'
expect ask 'gh api repos/o/r/issues -f title=x'
expect ask 'gh api repos/o/r/issues -F number=1'
expect ask 'gh api repos/o/r/issues --field title=x'
expect ask 'gh api repos/o/r/issues --input body.json'
expect ask 'gh api graphql -f query=x' # a read, but -f makes it look like a write: a known false positive
expect ask 'gh release create v1.0.0'
expect ask 'gh release edit v1.0.0 --notes x'
expect ask 'gh release delete v1.0.0'
expect ask 'gh release upload v1.0.0 a.zip'
expect ask 'git tag v1.0.0'
expect ask 'git tag -a v1.0.0 -m "release"'
expect ask 'git tag -d v1.0.0'
expect ask 'git -C repo tag v1'
expect ask 'ticket approve T1 123 yes'
expect ask '/path/to/plugin/bin/ticket approve T1 123 yes'
expect ask 'cd repo && ticket approve T1 123 yes'

## Passes
expect pass 'git status'
expect pass 'git log --oneline -5'
expect pass 'git pushx'
expect pass 'git fetch origin'
expect pass 'echo "git push"'
expect pass "grep -rn 'gh pr create' docs/"
expect pass 'gh pr list'
expect pass 'gh pr view 12'
expect pass 'gh pr checks 12'
expect pass 'gh pr diff 12'
expect pass 'gh issue list'
expect pass 'gh issue view 3'
expect pass 'gh gist list'
expect pass 'gh api repos/o/r'
expect pass 'gh api repos/o/r/pulls --jq ".[].number"'
expect pass 'gh release list'
expect pass 'gh release view v1.0.0'
expect pass 'gh run list'
expect pass 'git tag'
expect pass 'git tag -l'
expect pass "git tag --list 'v*'"
expect pass 'git tag -n'
expect pass 'git tag -n5'
expect pass 'git tag --contains HEAD'
expect pass 'git tag --merged main'
expect pass 'git tag --sort=-creatordate'
expect pass 'git tag | head -3'
expect pass 'ticket approve T1 123 no'
expect pass 'ticket pending'
expect pass 'ticket status'

## Other tools and inputs
got=$(decide '{"tool_name":"mcp__chat__send_message","tool_input":{"text":"hi"}}')
check "ask: an MCP tool routed to the hook (hooks.json matchers decide which)" '[ "$got" = ask ]'
out=$(printf '%s' '{"tool_name":"mcp__chat__send_message","tool_input":{}}' | bash "$HOOK")
check "ask: the reason names the tool" 'jq -r .hookSpecificOutput.permissionDecisionReason <<<"$out" | grep -q "mcp__chat__send_message"'
got=$(decide '{"tool_name":"Bash","tool_input":{}}')
check "pass: a Bash call with no command" '[ "$got" = pass ]'
got=$(decide '{}')
check "pass: an input with no tool name" '[ "$got" = pass ]'

# Without jq the hook cannot read the call, so it asks (and still prints valid JSON).
mkdir -p "$T/nojq"
for b in cat grep head; do ln -s "$(command -v $b)" "$T/nojq/$b"; done
out=$(printf '%s' "$(bash_cmd 'git status')" | PATH="$T/nojq" "$BASH" "$HOOK")
check "ask: jq missing, so any call that reaches the hook asks" '[ "$(jq -r .hookSpecificOutput.permissionDecision <<<"$out")" = ask ]'

finish
