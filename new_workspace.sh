#!/usr/bin/env bash
# Create workspaces/<name>/ as a copy of base/, with {{ws.<key>}} placeholders filled in.
# From the repo root:
#   ./new_workspace.sh <name> <workspace id, slug or UUID> [key=value ...]
# Values not given on the command line come from base/variables.json.
set -euo pipefail
cd "$(dirname "$0")"
if [ $# -lt 2 ]; then
  echo "usage: $0 <name> <workspace id, slug or UUID> [key=value ...]"
  echo "variables and their defaults (base/variables.json):"; jq -r 'to_entries[] | "  \(.key)=\(.value)"' base/variables.json
  exit 1
fi
NAME=$1 WORKSPACE=$2; shift 2
case "$NAME" in ''|*/*|.*) echo "invalid name: $NAME" >&2; exit 1;; esac
DEST="workspaces/$NAME"
[ -e "$DEST" ] && { echo "$DEST already exists" >&2; exit 1; }

vars=$(cat base/variables.json)
for kv in "$@"; do
  case "$kv" in *=*) ;; *) echo "expected key=value, got: $kv" >&2; exit 1;; esac
  k=${kv%%=*}
  jq -e --arg k "$k" 'has($k)' <<<"$vars" >/dev/null || { echo "unknown variable: $k (add it to base/variables.json first)" >&2; exit 1; }
  vars=$(jq --arg k "$k" --arg v "${kv#*=}" '.[$k] = $v' <<<"$vars")
done

mkdir -p "$DEST"
cp -R base/agents base/squads base/autopilots base/skills "$DEST/"

# Env vars carry key and value so perl needs no escaping of special characters
jq -r 'keys[]' <<<"$vars" | while read -r k; do
  v=$(jq -r --arg k "$k" '.[$k]' <<<"$vars")
  grep -rlF "{{ws.$k}}" "$DEST" | while read -r f; do
    WS_KEY=$k WS_VAL=$v perl -pi -e 's/\{\{ws\.\Q$ENV{WS_KEY}\E\}\}/$ENV{WS_VAL}/g' "$f"
  done || true
done

if left=$(grep -rn '{{ws\.' "$DEST"); then
  echo "unfilled placeholders (add them to base/variables.json):" >&2; echo "$left" >&2
  rm -rf "$DEST"; exit 1
fi

jq -n --arg w "$WORKSPACE" --argjson v "$vars" '{workspace: $w, runtime_match: "", variables: $v}' > "$DEST/workspace.json"
echo "created $DEST"
echo "next: ./apply.sh $NAME <runtime match>   (or set runtime_match in $DEST/workspace.json)"
