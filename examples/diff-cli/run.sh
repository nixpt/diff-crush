#!/usr/bin/env bash
# Run the diff CLI: ./run.sh <command> [args...]
#
# `-L` puts diff.crush (../../src), table.crush and the facet checkout on the
# import path. `--fs` grants the sandboxed file reads the commands need, rooted
# at the directory you ran the CLI from: file arguments are relative paths
# (the sandbox refuses absolute ones). DIFF_CLI_ROOT overrides the root.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CALLER_PWD="$PWD"
ROOT="$(cd "$HERE/../.." && pwd)"
REPOS="$(cd "$ROOT/.." && pwd)"
FACET_DIR="${FACET_DIR:-$REPOS/facet}"
[ -f "$FACET_DIR/facet.crush" ] || { echo "run: no facet.crush in $FACET_DIR (set FACET_DIR=)" >&2; exit 1; }
exec "${CRUSH:-crush}" run -L "$ROOT/src" -L "$REPOS/table-crush/src" -L "$FACET_DIR" --fs --fs-root "${DIFF_CLI_ROOT:-$CALLER_PWD}" "$HERE/main.crush" -- "$@"
