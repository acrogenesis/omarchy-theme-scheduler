#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
shell_dir="${OMARCHY_PATH:-/usr/share/omarchy}/shell"
lint=${QMLLINT:-/usr/lib/qt6/bin/qmllint}
[[ -d $shell_dir ]] || { echo "Missing Omarchy Shell at $shell_dir" >&2; exit 1; }

# Mirror Quickshell's qs.* imports without modifying the installed shell.
imports=$(mktemp -d)
trap 'rm -f "$imports/qs" && rmdir "$imports"' EXIT
ln -s "$(realpath "$shell_dir")" "$imports/qs"
"$lint" --ignore-settings --max-warnings 0 --unused-imports warning \
  -I "$imports" ./*.qml tests/*.qml Schedule.js
