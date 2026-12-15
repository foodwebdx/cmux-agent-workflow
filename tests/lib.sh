# Shared helpers for the plugin tests. Sourced by every tests/test-*.sh; tests/run.sh runs them all.
# Needs bash (3.2 is enough), git, jq and coreutils. cmux, claude and gh are stubs: nothing reaches a real cmux,
# a Claude session or GitHub.
set -uo pipefail

PLUGIN=${PLUGIN:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../plugins/cmux-agent-workflow" && pwd)}
T=$(mktemp -d "${TMPDIR:-/tmp}/cmux-aw-test.XXXXXX")
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT
pass=0 fail=0

ok() { pass=$((pass + 1)); echo "ok   $1"; }
ko() { fail=$((fail + 1)); echo "FAIL $1"; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }
finish() { echo "$(basename "$0"): $pass passed, $fail failed"; [ "$fail" -eq 0 ]; }

# Nothing from the session that runs the tests may leak in (cmux ids, ticket settings, plugin root).
for v in $(env | grep -oE '^(CMUX|TICKET|CLAUDE)_[A-Za-z0-9_]*'); do unset "$v"; done
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export GIT_CONFIG_NOSYSTEM=1 HOME="$T/home"
mkdir -p "$HOME"

# Stubs. Every call is appended to $STUB/<name>.log. Outputs come from files the tests write in $STUB:
#   cmux:   workspaces.json (workspace list), groups.json (workspace-group list), sidebar-state.<ref>, top.<ref>
#   claude: agents.json (claude agents), bg-fail (text printed by a failing `claude --bg`)
#   gh:     gh-merged (count printed by `gh pr list`)
STUB="$T/stub"
mkdir -p "$STUB" "$T/bin"
export STUB CMUX_BIN="$T/bin/cmux" CLAUDE_BIN="$T/bin/claude" PATH="$T/bin:$PLUGIN/bin:$PATH"

cat >"$T/bin/cmux" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB/cmux.log"
case "$1 ${2:-}" in
  "workspace list") cat "$STUB/workspaces.json" 2>/dev/null || echo '{"workspaces":[]}' ;;
  "workspace create")
    n=$(($(cat "$STUB/ws.counter" 2>/dev/null || echo 100) + 1)); echo $n >"$STUB/ws.counter"
    echo "OK workspace:$n" ;;
  "workspace-group list") cat "$STUB/groups.json" 2>/dev/null ||
    echo '{"groups":[{"name":"Leads","ref":"workspace_group:1","member_workspace_refs":[]}]}' ;;
  "workspace-group create") echo "OK workspace_group:2" ;;
  "sidebar-state --workspace") cat "$STUB/sidebar-state.$3" 2>/dev/null ;;
  "top --workspace") cat "$STUB/top.$3" 2>/dev/null ;;
  "tree --workspace") echo "pane:1 surface:5" ;;
esac
exit 0
EOF

cat >"$T/bin/claude" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB/claude.log"
agents="$STUB/agents.json"
case ${1:-} in
  agents) cat "$agents" 2>/dev/null || echo '[]'; exit 0 ;;
  stop) [ -f "$agents" ] && jq --arg id "$2" 'map(if .id == $id then .pid = null else . end)' "$agents" >"$agents.tmp" &&
          mv "$agents.tmp" "$agents"; exit 0 ;;
  rm) exit 0 ;;
esac
if [ "${1:-}" = --bg ]; then
  [ -f "$STUB/bg-fail" ] && { cat "$STUB/bg-fail"; exit 1; }
  name="" resume=""
  prev=""
  for a in "$@"; do
    [ "$prev" = -n ] && name=$a
    [ "$prev" = --resume ] && resume=$a
    prev=$a
  done
  if [ -n "$resume" ]; then # resume: the same session runs again
    jq --arg s "$resume" 'map(if .sessionId == $s then .pid = 999 else . end)' "$agents" >"$agents.tmp" && mv "$agents.tmp" "$agents"
  else # like the real CLI (2.1.347), --bg ignores --session-id and picks its own id
    sid=$(uuidgen | tr '[:upper:]' '[:lower:]')
    jq -n --arg n "$name" --arg s "$sid" \
      '[{name: $n, sessionId: $s, id: $s[0:8], pid: 999, status: "busy", state: "running", kind: "background", startedAt: 1}]' >"$agents"
  fi
  echo "started"
fi
exit 0
EOF

cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB/gh.log"
[ "${1:-} ${2:-}" = "pr list" ] && cat "$STUB/gh-merged" 2>/dev/null || echo 0
exit 0
EOF
chmod +x "$T/bin/cmux" "$T/bin/claude" "$T/bin/gh"

# macOS ships uuidgen and shasum; some Linux images do not. Fill the gap for the tests only.
if ! command -v uuidgen >/dev/null 2>&1; then
  printf '#!/usr/bin/env bash\ncat /proc/sys/kernel/random/uuid\n' >"$T/bin/uuidgen"; chmod +x "$T/bin/uuidgen"
fi
if ! command -v shasum >/dev/null 2>&1; then
  printf '#!/usr/bin/env bash\nexec sha1sum "$@"\n' >"$T/bin/shasum"; chmod +x "$T/bin/shasum"
fi

reset_stubs() { rm -f "$STUB"/*.log "$STUB"/*.json "$STUB"/sidebar-state.* "$STUB"/top.* "$STUB/bg-fail" "$STUB/gh-merged"; }

# A scratch repo with an empty first commit on main and the ticket folders ignored. Prints its path.
new_repo() { # name
  local r="$T/$1"
  git init -q -b main "$r"
  printf '.claude/worktrees/\n.claude/tickets/\n' >"$r/.gitignore"
  git -C "$r" add .gitignore
  git -C "$r" commit -q -m init
  (cd "$r" && pwd -P)
}

# Replaces the brief skeleton with a filled one, so `ticket launch` accepts it.
fill_brief() { # repo, key
  printf '# Lead brief: %s\n\nSummary: lead-%s: test ticket\n' "$2" "$2" >"$1/docs/briefs/lead-$2.md"
}

# One workspace whose directory is the given folder, as `cmux workspace list --json` prints it.
workspace_at() { # ref, directory
  jq -n --arg r "$1" --arg d "$2" '{workspaces: [{ref: $r, current_directory: $d}]}' >"$STUB/workspaces.json"
}

# One session in `claude agents --json`.
agent() { # name, session id, pid ("" for none), status, [state], [waitingFor], [kind]
  jq -n --arg n "$1" --arg s "$2" --arg p "$3" --arg st "$4" --arg state "${5:-running}" --arg w "${6:-}" --arg k "${7:-background}" \
    '[{name: $n, sessionId: $s, id: $s[0:8], pid: (if $p == "" then null else ($p | tonumber) end), status: $st,
       state: $state, waitingFor: (if $w == "" then null else $w end), kind: $k, startedAt: 1}]' >"$STUB/agents.json"
}

# Removes a line NAME=... from a ticket's state file (portable: no sed -i).
drop_state() { # file, name
  grep -v "^$2=" "$1" >"$1.tmp"; mv "$1.tmp" "$1"
}
