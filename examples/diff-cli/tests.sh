#!/usr/bin/env bash
# Golden-output tests for the diff CLI. Each case's output (stdout+stderr) is
# compared with a committed snapshot under snapshots/ by snapshot-crush, so a
# change shows up as a unified diff instead of a hand-written expected string.
#
#   ./tests.sh                    # check
#   UPDATE_SNAPSHOTS=1 ./tests.sh # re-approve everything
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

WORK=".snap-work"
SNAP="$HERE/../../../snapshot-crush/examples/snap/run.sh"
CLI="./run.sh"
[ -x "$SNAP" ] || { echo "tests: no snap CLI at $SNAP (expected snapshot-crush beside diff-crush)" >&2; exit 1; }

rm -rf "$WORK"
mkdir -p "$WORK"

printf 'a\nb\nc\n' > "$WORK/old.txt"
printf 'a\nB\nc\nd\n' > "$WORK/new.txt"
printf 'garbage\n' > "$WORK/bad.patch"

failed=0

# snap_check <name> <command...>: run it and snapshot its output.
snap_check() {
    local name="$1"
    shift
    local out="$WORK/$name.out"
    "$@" > "$out" 2>&1
    "$SNAP" check snapshots "$name" "$out" || failed=1
}

snap_check stat "$CLI" stat "$WORK/old.txt" "$WORK/new.txt"
snap_check unified "$CLI" unified "$WORK/old.txt" "$WORK/new.txt"
snap_check no-changes "$CLI" unified "$WORK/old.txt" "$WORK/old.txt"
"$CLI" unified "$WORK/old.txt" "$WORK/new.txt" > "$WORK/change.patch"
snap_check apply "$CLI" apply "$WORK/old.txt" "$WORK/change.patch"
snap_check garbage-patch "$CLI" apply "$WORK/old.txt" "$WORK/bad.patch"

# Exit status: a missing input is a bad argument (2), a bad patch is a failure (1).
if "$CLI" stat "$WORK/nope.txt" "$WORK/new.txt" >/dev/null 2>&1; then
    echo "FAIL missing file exited 0"
    failed=1
else
    status=$?
    if [ "$status" -eq 2 ]; then
        echo "ok   missing file exits 2"
    else
        echo "FAIL missing file exits $status, want 2"
        failed=1
    fi
fi

if "$CLI" apply "$WORK/old.txt" "$WORK/bad.patch" >/dev/null 2>&1; then
    echo "FAIL garbage patch exited 0"
    failed=1
else
    status=$?
    if [ "$status" -eq 1 ]; then
        echo "ok   garbage patch exits 1"
    else
        echo "FAIL garbage patch exits $status, want 1"
        failed=1
    fi
fi

if [ "$failed" -ne 0 ]; then
    exit 1
fi
echo "all diff-cli tests passed"
