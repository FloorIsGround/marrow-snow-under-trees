# Verification

The target is Minecraft Java 26.4.1 with Marrow 0.3.25+ (reproducible release build on Marrow 0.3.26 and Blood 0.0.26; live benchmarks also verified on Marrow 0.3.31). All live worlds used disposable fleet slots. The test scripts and scenario carry a `.txt` suffix so an unpacked checkout passes Marrow’s sandbox. The scripts run on a Linux coordinator with Bash and GNU tools.

## Version 0.1.3 chunk-generation and snowfall hot-path optimization

During chunk promotion (`on_chunk_gen`), non-canopy chunks now exit immediately after `heightmap_y_batch`. Chunks with at least 12 canopy-gap columns read blocks and block light in a single `MCS1` `chunk_snapshot(CHUNK_SNAPSHOT_NO_BIOMES)` call into a reusable server-state buffer, rejecting occupied ground, empty/unloaded supports, and high block light in memory before querying `biome_climate_at`. Exact per-column `biome_climate_at` is checked before any leaf tag or support lookup, and a stack-allocated per-chunk direct-mapped cache deduplicates `block_state_name`, `Data.tag_has`, `block_facts`, and `block_state_with` calls across repeated block states. `snow_below` and `on_block_random_tick` likewise check ground occupancy and block light before biome and leaf-tag queries, avoid re-resolving `minecraft:snow` on rejected columns, and skip redundant snow-cap block-key lookups on snow random ticks.

- **Local and SimHost checks (Marrow 0.3.26 / Blood 0.0.26):** All 16 unit and SimHost tests pass (including new tests for full-chunk snapshot path with isolated single-column warm/snowy biome boundaries, scalar fallback below the snapshot threshold, and zero-gap chunks), `blood check`, `blood lint` (0 findings), `marrow check --sandbox --strict-wiring --blood`, `marrow pack`, `marrow fuse --compile --release --sandbox --check-sides`, `marrow fuzz` (100 runs / 6,000 steps / fault rate 0.1, 0 traps), 4,096 VM fuzz cases for `canopy_gap`, and 1,024 native fuzz seeds for mixed canopies.
- **Bit-for-bit live equivalence (MC 26.4.1 / Marrow 0.3.31, seed 42):** Side-by-side comparison of the previous and optimized `on_chunk_gen` scanners on live Overworld spawn and snowy taiga chunks reported 0 placement or state mismatches across all promoted chunks.
- **Paired interleaved live benchmark (MC 26.4.1 / Marrow 0.3.31, seed 42, 8 alternating rounds per chunk after 1 warmup round, 0 errors across 18 chunks):**
  - Warm forest chunks (`n == 0`, 8 chunks): **258.4 µs → 63.8 µs** median (**4.05×** faster, −75.3%; mean **287.3 µs → 92.9 µs**).
  - Snowy and boundary forest chunks (`n > 0`, 10 chunks): **490.7 µs → 116.2 µs** median (**4.22×** faster, −76.3%; mean **561.4 µs → 170.3 µs**; max **1,170.1 µs → 673.4 µs**).
- **Single-shot live chunk promotion (MC 26.4.1 / Marrow 0.3.31, seed 42, first-pass promotion):**
  - Warm spawn forest (18 matched steady-state chunks): **534.1 µs → 181.7 µs** median (**2.94×** total; post-heightmap loop **446.9 µs → 124.1 µs**, **3.60×**).
  - Warm taiga-adjacent forest (6 matched chunks): **644.4 µs → 237.5 µs** median (**2.71×** total).
  - Snowy and boundary forest (11 matched chunks): **925.8 µs → 356.8 µs** median (**2.59×**), mean **1,991.2 µs → 536.4 µs** (**3.71×**).

## Version 0.1.1 multiplayer regression

A remote client carrying the mod received a world-load callback on Marrow 0.3.25. Attempting to register server random tick watches there caused a denied service call. World identity now distinguishes a remote connection from a local world. Dedicated servers can still report an unset identity during startup, so the startup path accepts that state.

All 13 tests passed, including the new simulation of remote Marrow, vanilla, LAN and Realm connections followed by a local world. Strict wiring, sandbox, Blood checks, source packaging, native fusion and digest verification passed.

A mixed-pack remote client connected to a Linux server, disconnected and rejoined. All 69 replay steps passed with zero traps, and the server registered its watches. A separate Windows integrated-world replay passed 341 steps. Both Linux and Windows also passed a two-process dedicated server test. The two dedicated tests placed a 16×16 spruce canopy with snow on top and air above a stone floor. At a one-layer cap and random tick speed 4,096, one stepped tick during precipitation put snow on 66 ground cells on Linux and 46 on Windows. Exact plot counts can vary between runs.

## Version 0.1.0 baseline

The following checks describe the original gameplay validation.

### Local checks

Run `bash tests/verify.sh.txt` from a checkout with the matching toolchain active. The script uses `marrow sdk path` by default. Set `MARROW_SDK` for a separate SDK and `MARROW_LIB` if the CLI cannot find the matching runtime library.

The verification run passed Blood type checking and lint with zero findings, Marrow sandbox and strict wiring checks, both test runners, scenario validation, source packaging, release fusion and archive inspection. The fused mod contained zero assets. The 12 Blood tests also passed in a separate guarded native run.

- Six pure tests cover resource IDs, exclusions, height arithmetic at both integer extremes, support tag precedence, snow limits and sampling. Blood’s VM ran 4,096 coverage-guided cases for the height predicate.
- Six SimHost tests exercise the actual hooks in a modeled world. The seeded test ran 1,024 native cases starting at seed 42, each with 16 columns. Fixtures include warm and excluded biomes, a tagged custom leaf, an untagged imitation, unsupported and occupied positions, negative chunk coordinates, and both weather paths. Config reload, malformed lists, tag overrides and the exact light cutoff are covered here.
- The independent Marrow fuzzer ran 100 episodes of 60 steps at fault rate 0.1 with seed 42. There were zero traps or reported violations. It found zero custom blocks to fuzz, so this is a runtime smoke check. Behavioral evidence comes from the hook tests and the Minecraft runs below.

### Dedicated servers

All ten modes passed on both Linux and Windows dedicated servers. The 20 accepted cases include fresh runs of the baseline and disabled mode after extending the wait for terrain. The protection checks produced snow on 60 of 64 cold control cells on Linux and 64 of 64 on Windows. Both servers preserved the protected cells, advanced by exactly one tick on command and preserved the saved edits on restart.

Set `FLEET_HOSTS` to the target disposable fleet host IDs and `OUT` to an absolute directory outside the checkout. The server script stages a fresh mod config for each nondefault mode and checks conditional server messages. It rejects command errors, exceptions, traps and mod warnings.

```sh
for mode in baseline default generation snowfall disabled excluded distribution controls lifecycle restart; do
    bash tests/e2e/server.sh.txt "$mode" "$FLEET_HOSTS" "$OUT" || exit 1
done
```

| Mode | Live check |
| --- | --- |
| `baseline` | A world without this mod has bare, non-snowy grass under the sampled spruce canopies. |
| `default` | Newly generated ground gets one layer and snowy grass. During a storm both pre-covered and initially bare canopies admit snow. |
| `generation` | Fresh chunks receive snow. Later storms leave the cleared test floor alone while vanilla still covers leaves. |
| `snowfall` | Terrain starts bare and fills during a storm. |
| `disabled` | Both paths leave the ground untouched. Vanilla snow still appears on leaves. |
| `excluded` | Snowy taiga stays bare at generation and in a storm. Adjacent snowy plains fill normally. |
| `distribution` | At random tick speed 3, compare every initially bare column under the canopy to vanilla’s placement on top. Count separate opportunities under pre-covered leaves. |
| `controls` | Check a cold positive control, warm plains, roofs above and below leaves, barrier, ice, bottom slabs, strong light, carpet, a chest and existing three-layer snow. |
| `lifecycle` | A zero accumulation limit and a frozen world produce no snow. A single step advances game time by one. After resuming and clearing the floor, remove the load tickets, verify unloading, let a storm run and reload in clear weather. Check all 1,024 cells for catch-up. |
| `restart` | Clear one natural snow layer, place polished andesite at another site, flush to disk and reopen the same save in a second server process. A clear restart preserves those edits. A storm refills only the empty site. |

The natural terrain check uses the default world generator and seed 42. The driver disables random ticks before loading the forest. An early test required six fixed spruce columns. A read-only observation showed open sky and vanilla snow at a position that had a canopy on other runs. At a second position an intermittent mismatch did not recur in eight instrumented saves. The current test identifies spruce leaves and snowy taiga independently of the ground result, requires at least six of eight sampled canopies and checks the ground and grass state under every one it finds. It also allows extra time for chunk promotion on busy hosts.

Weather tests use elevated, player-built canopies and vanilla `fillbiome` in the existing loaded chunks. Most storm tests raise the random tick speed and sprint the server. The separate distribution case keeps the default rule. All 512 initially bare positions matched vanilla on each of the three hosts, including the empty positions. The Linux runs saw snow in 204 and 181 fresh columns, with 197 and 174 filled under existing caps. The Windows run saw 213 fresh and 204 capped. Counts vary by run.

### Integrated clients and fleet fuzzing

```sh
marrow-fleet run --marrow-runtime 0.3.25 --hosts "$FLEET_HOSTS" --schedule queue --kind client \
    --mod "$PWD" --scenario "$PWD/tests/e2e/grove.json.txt" --out-dir "$OUT/client" \
    --timeout 420 --expect-shot before.png --expect-shot after.png \
    --expect-log 'Generation=true snowfall=true excluded=0' \
    --forbid-log TRAP_ --forbid-log CMD_EXEC_FAIL \
    --forbid-log 'Marrow/snow-under-trees WARN' --forbid-log 'Marrow/snow-under-trees ERROR'
marrow-fleet run --marrow-runtime 0.3.25 --hosts "$FLEET_HOSTS" --schedule queue --kind fuzz \
    --mod "$PWD" --fuzz-runs 100 --fuzz-steps 60 --fuzz-fault-rate 0.1 \
    --seed 42 --out-dir "$OUT/fuzz"
```

Two Linux hosts and one Windows host each reported **47/47 live client checks** and passed the fleet fuzz run. Offline scenario validation reported 46 steps. The client builds two spruce canopies and a plank roof in a superflat world. It checks air before the storm and actual block states afterward, including layer depth, the snowy grass flag, carpet, slab and roof. The scenario requires nonblank before/after screenshots, strict inputs and logs, and zero dropped commands. The log allowlist covers offline authentication and Realms requests. Screenshots were inspected locally and are excluded from the source distribution.

### Heightmap comparison

Run `bash tests/e2e/heights.sh.txt "$FLEET_HOSTS" "$OUT"` with Python 3 available. The script instruments a temporary copy of the mod. It times the production pair of batched heightmap reads against two scalar reads for each of 256 columns. It checks every value, rejects unavailable heights, warms both paths once and alternates their order across eight timed rounds in each of nine chunks.

One Linux run produced 41,472 matching height values including warm-up. The median of the nine per-chunk mean times was 70.026 µs for the batch pair and 147.624 µs for the 512 scalar calls. This measures only height reads during chunk promotion. Host load and runtime warm-up affect results. It does not measure whole-chunk generation time, server TPS or client frame rate.

### Limits

The Forge reference supplied the behavior and configuration contract. No side-by-side Forge timing or block-for-block comparison was performed. Random ticks on already covered canopies approximate weather opportunities. Hot config changes were exercised through SimHost, while the dedicated tests used files loaded at startup. Cross-mod interactions with other snow writers and arbitrary modded collision shapes remain unverified.

On the tested host, asking for live snow survival during chunk promotion could wait on that same chunk. Generation uses static support facts and tags to avoid that lookup. The active weather path still uses the live survival check. If the host accepts only part of a generation batch, the mod logs the short write and discards the remainder to avoid applying stale changes later.
