#!/usr/bin/env bash
# Static checks CI can run without Claude Code: the manifests parse and agree, hooks point at scripts that exist,
# and every shell script parses. `claude plugin validate` does more and stays a local step (see README).
. "$(dirname "$0")/lib.sh"
REPO=$(cd "$PLUGIN/../.." && pwd)
MP="$REPO/.claude-plugin/marketplace.json"
PJ="$PLUGIN/.claude-plugin/plugin.json"
HJ="$PLUGIN/hooks/hooks.json"

for f in "$MP" "$PJ" "$HJ"; do
  check "json: ${f#"$REPO"/} parses" 'jq empty "$f" 2>/dev/null'
done
check "plugin.json: version is MAJOR.MINOR.PATCH" 'jq -r .version "$PJ" | grep -Eq "^[0-9]+\.[0-9]+\.[0-9]+$"'
check "marketplace: lists the plugin by the name in plugin.json" '[ "$(jq -r ".plugins[0].name" "$MP")" = "$(jq -r .name "$PJ")" ]'
check "marketplace: its source folder is the plugin" '[ "$(cd "$REPO/$(jq -r ".plugins[0].source" "$MP")" && pwd)" = "$PLUGIN" ]'

missing=$(jq -r '.hooks[][].hooks[].command' "$HJ" | grep -oE 'hooks/scripts/[A-Za-z0-9._-]+' | sort -u |
  while read -r s; do [ -f "$PLUGIN/$s" ] || echo "$s"; done)
scripts=$(jq -r '.hooks[][].hooks[].command' "$HJ" | grep -oE 'hooks/scripts/[A-Za-z0-9._-]+' | sort -u | grep -c .)
check "hooks.json: every command points at a script that exists ($scripts scripts)" '[ "$scripts" -ge 3 ] && [ -z "$missing" ]'
check "hooks.json: every command has a timeout" '[ "$(jq "[.hooks[][].hooks[] | select(.timeout == null)] | length" "$HJ")" -eq 0 ]'

for s in "$PLUGIN"/bin/ticket "$PLUGIN"/hooks/scripts/*.sh "$REPO"/tests/*.sh; do
  check "bash -n: ${s#"$REPO"/}" 'bash -n "$s"'
done
check "bin/ticket is executable" '[ -x "$PLUGIN/bin/ticket" ]'

finish
