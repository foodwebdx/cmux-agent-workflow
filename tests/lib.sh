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
#   cmux:   version (cmux --version), workspaces.json (workspace list: [{id, cwd, group_id}], filtered by --cwd and
#           --id), groups.json (workspace group list), terminals.<ws> (terminal list --workspace <ws>),
#           process.<term> (terminal <term> process show), caller-ws (workspace caller show; caller needs
#           CMUX_TUI_TERMINAL_ID, as in a cmux terminal)
#   claude: agents.json (claude agents), bg-fail (text printed by a failing `claude --bg`), bg-env (env of `claude --bg`)
#   gh:     gh-merged (count printed by `gh pr list`)
STUB="$T/stub"
mkdir -p "$STUB" "$T/bin"
export STUB CMUX_BIN="$T/bin/cmux" CLAUDE_BIN="$T/bin/claude" PATH="$T/bin:$PLUGIN/bin:$PATH"

cat >"$T/bin/cmux" <<'EOF'
#!/usr/bin/env bash
[ "${1:-}" = --version ] || printf '%s\n' "$*" >>"$STUB/cmux.log" # the version check is not part of what tests read
opt() { # value of option $1 among the remaining words
  local want=$1 prev=""
  shift
  for a in "$@"; do [ "$prev" = "$want" ] && { echo "$a"; return; }; prev=$a; done
}
case "$1 ${2:-} ${3:-}" in
  "--version  ") cat "$STUB/version" 2>/dev/null || echo "cmux 2.0.0 (stub)" ;;
  "workspace list "*)
    cwd=$(opt --cwd "$@") id=$(opt --id "$@")
    jq --arg c "$cwd" --arg i "$id" '[.[] | select(($c == "" or .cwd == $c or (.cwd | startswith($c + "/")))
      and ($i == "" or .id == $i))]' "$STUB/workspaces.json" 2>/dev/null || echo '[]' ;;
  "workspace create "*)
    n=$(($(cat "$STUB/ws.counter" 2>/dev/null || echo 100) + 1)); echo $n >"$STUB/ws.counter"
    echo "{\"value\":{\"workspace_id\":\"ws_$n\",\"terminal_id\":\"term_$n\",\"tab_id\":\"tab_$n\"}}" ;;
  "workspace caller show"|"terminal caller show")
    [ -n "${CMUX_TUI_TERMINAL_ID:-}" ] || { echo '{"code":"caller.unknown"}' >&2; exit 1; }
    if [ "$1" = workspace ]; then echo "{\"id\":\"$(cat "$STUB/caller-ws" 2>/dev/null || echo ws_42)\"}"
    else echo "{\"id\":\"$CMUX_TUI_TERMINAL_ID\"}"; fi ;;
  "workspace group list") cat "$STUB/groups.json" 2>/dev/null || echo '[{"id":"grp_1","name":"Leads","collapsed":true}]' ;;
  "workspace group create") echo '{"value":{"id":"grp_2","name":"Leads","collapsed":true}}' ;;
  "terminal list "*) cat "$STUB/terminals.$(opt --workspace "$@")" 2>/dev/null || echo '[]' ;;
  "terminal "*" process") cat "$STUB/process.$2" 2>/dev/null || echo '{}' ;;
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
  env | grep '^CMUX_' >"$STUB/bg-env" || true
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
    [ -f "$STUB/bg-nopid" ] && jq 'map(.pid = null)' "$agents" >"$agents.tmp" && mv "$agents.tmp" "$agents" # not listed yet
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

reset_stubs() {
  rm -f "$STUB"/*.log "$STUB"/*.json "$STUB"/terminals.* "$STUB"/process.* "$STUB/bg-fail" "$STUB/bg-env" "$STUB/gh-merged" \
    "$STUB/version" "$STUB/caller-ws" "$STUB/ws.counter" "$STUB/bg-nopid"
}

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

# One workspace with a terminal in the given folder, as `cmux workspace list --json` prints it (cwd is the stub's
# own field: the real list filters with --cwd).
workspace_at() { # id, directory, [group id]
  jq -n --arg r "$1" --arg d "$2" --arg g "${3:-}" '[{id: $r, cwd: $d, group_id: (if $g == "" then null else $g end)}]' \
    >"$STUB/workspaces.json"
}

# The terminal of workspace <id> runs Claude: cmux reports a claude-code program status for it.
claude_in() { # ws id
  echo '[{"id":"term_7","extra":{"program_status":[{"app":"claude-code","state":"idle"}]}}]' >"$STUB/terminals.$1"
}

# One session in `claude agents --json`.
agent() { # name, session id, pid ("" for none), status, [state], [waitingFor], [kind]
  jq -n --arg n "$1" --arg s "$2" --arg p "$3" --arg st "$4" --arg state "${5:-running}" --arg w "${6:-}" --arg k "${7:-background}" \
    '[{name: $n, sessionId: $s, id: $s[0:8], pid: (if $p == "" then null else ($p | tonumber) end), status: $st,
       state: $state, waitingFor: (if $w == "" then null else $w end), kind: $k, startedAt: 1}]' >"$STUB/agents.json"
}

# A real process tree for view checks: a shell whose child runs with the given command line (exec -a), like a cmux
# terminal running Claude. Prints the shell's pid; the terminal's process record points at it.
fake_terminal() { # terminal id, child command line
  bash -c '(exec -a "$0" sleep 60) & wait' "$2" >/dev/null 2>&1 &
  local root=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do ps -A -o command= | grep -q "^$2" && break; sleep 0.1; done
  echo "{\"pid\": $root, \"executable\": \"/bin/sh\", \"foreground_executable\": \"/opt/claude/versions/x\"}" >"$STUB/process.$1"
  echo "$root"
}
end_terminal() { pkill -P "$1" 2>/dev/null; kill "$1" 2>/dev/null; wait "$1" 2>/dev/null; return 0; } # root pid

# A process that looks like a running `ticket watch` (bash <dir>/ticket watch, with a sleep under it). Prints its pid.
fake_watch() {
  mkdir -p "$T/fake"
  printf 'sleep 60\n' >"$T/fake/ticket"
  bash "$T/fake/ticket" watch >/dev/null 2>&1 &
  local pid=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do ps -p "$pid" -o command= | grep -q 'ticket watch' && break; sleep 0.1; done
  echo "$pid"
}

# Removes a line NAME=... from a ticket's state file (portable: no sed -i).
drop_state() { # file, name
  grep -v "^$2=" "$1" >"$1.tmp"; mv "$1.tmp" "$1"
}
