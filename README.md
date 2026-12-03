# diff.crush

Line diffs and unified patches in Crush: align two texts, print the patch, and
apply one.

```crush
import diff

let patch = diff.diff_unified("a\nb\nc\n", "a\nX\nc\n", "a/f.txt", "b/f.txt")
// --- a/f.txt
// +++ b/f.txt
// @@ -1,3 +1,3 @@
//  a
// -b
// +X
//  c

let applied = diff.diff_apply("a\nb\nc\n", patch)
// { ok: true, text: "a\nX\nc\n", error: "" }
```

## API

| Function | Result |
|---|---|
| `diff_lines(old, new)` | `[Change]` — the alignment, in order |
| `diff_unified(old, new, old_name, new_name)` | patch text, three lines of context |
| `diff_unified_context(old, new, old_name, new_name, context)` | patch text, `context` lines |
| `diff_apply(old, patch)` | `{ ok, text, error }` |

A change is a map:

```
"kind": "equal" | "delete" | "insert"
"old":  Int   0-based old line index, or the old position for an insert
"new":  Int   0-based new line index, or the new position for a delete
"text": String
```

`diff_unified` returns `""` when the texts are identical. `diff_apply` verifies
every context and deleted line and refuses the patch (`ok: false` with a message)
rather than applying it against different text.

## How it works

The alignment is a longest-common-subsequence over lines. Before that, the
common prefix and suffix are trimmed — which is where almost all of a
formatter's diff lives — so a one-line edit in a 400-line file costs one cell
row, not 160,000.

The DP is O(n·m) time and memory. A middle region larger than **250,000 cells**
(roughly 500×500 lines) is not aligned: it becomes "delete all, insert all",
which is still a correct patch, just not a minimal one. Raise the VM's step
budget for very large files; a 400-line region runs comfortably.

Hunks use three lines of context by default and are merged when the equal gap
between two changes is at most twice the context, the same rule as `git diff`.
A file whose only difference is the final newline is marked the standard way:

```
@@ -1 +1 @@
-a
\ No newline at end of file
+a
```

`diff_apply` honours that marker, so `diff_apply(old, diff_unified(old, new))`
returns `new` exactly, newline state included. The patches also apply with GNU
`patch` (`-p1` on the `a/`…`b/` names). Text that is not a patch at all comes
back as `ok: false` rather than the input unchanged, and blank lines after the
patch are ignored.

## Limits

- **Line-based.** A line that only changes indentation shows as a `-`/`+` pair.
  That is what a unified diff is; polish's `--diff` output is therefore honest
  but not minimal for a wholesale reindent.
- **`\n` only.** A CRLF file keeps its `\r`, so its lines compare unequal to
  the same text without it (the patch is still correct).
- No rename, mode, or binary support, and no merge/3-way apply.
- `capsule.toml` reports the builtins `arr_set` and `seq.slice` (array element
  writes and row copies); no host capability is needed.

## Tests and style

```sh
./run-tests.sh                 # four crush-test suites
./bench.sh                     # benches/bench_diff.crush (needs --time)
./scripts/style.sh             # polish: fmt --check + lint
crush-pkg check                # 19 functions, no host capabilities
examples/diff-cli/tests.sh     # CLI golden-output snapshots
```

The suites run on [crush-test](../crush-test) (`CRUSH_TEST_DIR=`, default
`../crush-test/src`); `tests/test_property.crush` checks over seeded random
texts that `diff_apply(old, diff_unified(old, new)) == new`, that a text against
itself has no patch, and that every line is accounted for exactly once on both
sides.

`scripts/style.sh` runs [polish](../polish) (`POLISH_DIR=`, default `../polish`)
and is strict: any finding fails, `P-LINE-LEN` included. A formatting failure
prints the patch `polish fmt` would apply, not just the file name.

## Example CLI

`examples/diff-cli` wraps the library with [facet](../facet) for arguments and
[table.crush](../table-crush) for `stat`. Inputs are read through the
filesystem sandbox rooted at the directory you run it from, so file arguments
are relative paths:

```sh
cd examples/diff-cli
./run.sh stat old.txt new.txt                     # table + "+2 -1"
./run.sh unified old.txt new.txt > change.patch   # a patch file
./run.sh apply old.txt change.patch               # the new text
./run.sh --help
./tests.sh                                        # snapshot checks
```

Exit status: 0 ok, 1 patch does not apply, 2 bad arguments. `run.sh` passes
`--fs --fs-root "$PWD"`; `DIFF_CLI_ROOT=` roots it elsewhere, since the sandbox
refuses absolute paths.

`tests.sh` compares each case's output (stdout and stderr) with a committed
snapshot under `examples/diff-cli/snapshots/` using
[snapshot-crush](../snapshot-crush)'s `snap` CLI, so a change reads as a unified
diff rather than a hand-written expected string. Exit statuses are asserted
separately. After an intentional change:

```sh
UPDATE_SNAPSHOTS=1 ./tests.sh    # re-approve, then re-run without it to check
```

## Benchmarks

`bench.sh` runs `benches/bench_diff.crush` through
[crush_bench](../crush-test) (warmup + 3 samples, p50/p95/ops-per-second). It
needs the `time` capability, so it is a measurement, not a gate, and stays out
of `run-tests.sh` and `check-crush.sh`. One run on this machine:

| case | p50 | ops/s | changed lines |
| --- | --- | --- | --- |
| lines lcs 300x300 | 126 ms | 7.9 | 60 |
| lines lcs 480x480 (cap edge) | 318 ms | 3.1 | 60 |
| lines coarse 800x800 | 12 ms | 83.3 | 1502 |
| lines trimmed 2000 | 20.5 ms | 48.8 | 2 |
| unified 300x300 | 127 ms | 7.9 | — |
| apply 300x300 | 3.0 ms | 333 | — |

The middle region is what the DP pays for: 223,200 cells at the cap edge cost
about 25x the coarse fallback measured on 800 lines, which is why the cap
exists. The coarse patch is not minimal (1,502 changed lines against 60) but it
is bounded and still applies. The 2,000-line case was paying for text splitting,
not the alignment (the trim leaves a 1x1 region): `split_lines` now uses the
native `str.split` with the trailing empty part dropped, which took it from
210 ms to 20.5 ms — and the coarse and apply cases down with it.

## License

Licensed under either of [MIT](LICENSE-MIT) or [Apache License 2.0](LICENSE-APACHE) at
your option.
