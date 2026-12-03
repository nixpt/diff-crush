#!/usr/bin/env bash
# Runs benches/bench_*.crush. They use time.now_ms, so they need `--time` and
# stay out of run-tests.sh; the numbers are measurements, not a gate.
set -euo pipefail
cd "$(dirname "$0")"

CRUSH_TEST_DIR="${CRUSH_TEST_DIR:-../crush-test/src}"
if [ ! -f "$CRUSH_TEST_DIR/crush_bench.crush" ]; then
    echo "bench: no crush_bench.crush under $CRUSH_TEST_DIR (set CRUSH_TEST_DIR=)" >&2
    exit 1
fi

for b in benches/bench_*.crush; do
    echo "--- $b ---"
    crush run -L src -L "$CRUSH_TEST_DIR" --time --max-steps "${TEST_MAX_STEPS:-200000000}" "$b"
done
