# Exact V0.2B WebGL handle-table mitigation (candidate)
This is a narrow, reproducible **export transformation**, not a fork of the combat engine, a hand-edited exported file, or a general Godot version patch. The existing a921418 gameplay PCK, official Godot 4.8 WASM, HTML, icon and both worklets remain byte-identical. Only the known generated JS bridge is transformed. This is not a claim that every Web memory path is leak-free.

## Why
The V0.2B [memory diagnosis](../../docs/evidence/v02/b/memory/README.md) verified high-water dense Emscripten GL handle tables with stable live handles. A separate actual 60s diagnostic-only instrumented original loader found counter1437→34859, buffers alloc333→19897/delete280→19848/live49, VAOs177→11147/delete156→11128/live19, syncs49→2934/delete45→2930/live4. FBO and texture allocations also occur beyond startup. This measurement is not a clean FPS benchmark.

A global monotonic ID is shared across GL resource tables. Changing only three hot arrays would leave a later allocation in another table exposed to the same high-water expansion. The source-owned helper replaces all 12 resource tables with sparse Map-backed storage and compact initialized ranges, direct method calls (no Proxy on hot paths). It retains the same logical array length, historic initialized null versus uninitialized hole/future undefined, successful/failing creation behavior, per-wrapper cleanup/error paths, context registration, and monotonically increasing IDs (no stale ID alias from reuse). Invalid out-of-order writes preserve holes; non-index numeric properties are preserved as extra entries. The valid production path should use a single contiguous range per active table, with actual live entries bounded by live handles, not the logical high-water. Eventual numeric rollover is not addressed in this narrow change.

## Reproduce
The official unmodified raw export must match **all seven SHA256 pins** in transform_export.py. Do not substitute another build or edit a generated loader by hand.

```sh
python tools/web_memory/transform_export.py /path/to/exact-official-export /new/output
python tools/web_memory/test_transform.py /path/to/exact-official-export
node --test tools/web_memory/test_sparse_gl_table.cjs
node --check /new/output/index.js
```

The transformer requires a new output directory, rejects any changed input hash, and counts the exact GL initializer, allocator, 6 writes, 10 deletes and audited reads per table. The transformed JS is deterministic and generates WEB_MEMORY_PATCH.json with source runtime, helper/JS hashes, file hashes, and replacement counts. Every other export file is byte-identical. The helper's differential tests cover zero/unbind, deleted/historical/future and invalid-hole semantics, 5,000 deterministic mixed operations across 12 tables, 120,000 monotonic IDs with bounded live entries/one initialized range. These tests alone are not actual browser/driver proof.

For the existing V6 delivery, stage reproducibly (no publication by this script):

```sh
python tools/web_memory/stage_site.py /new/output /prior/v6/dist /new/site <transform-source-sha>
python tools/web_memory/stage_site.py /new/output /prior/v6/dist /new/site-final <transform-source-sha> --repo-snapshot <verified-remote-main-sha>
```

Omitting --repo-snapshot marks the result test-only. For deployment use a **unique versioned JS alias and SW version** on the existing origin, preserving the original PCK and lossless decoded WASM. Keep the exact tested wrapper and transformer manifest; source runtime SHA remains a921418, separately record transformation source SHA and patched JS hash. Never reuse the old loader URL or reset saves.

## Acceptance (before claiming scoped mitigation GO)
Independent extracted generated-wrapper semantic differential; actual WebGL rendering/touch and reload; phase-matched clean paired pacing and real heap snapshots of live handle counts and retained backing capacity; 6×4 actual cycles plus literal 60min visible ×1 (no duplicate receipts/errors or drift), same-origin migration, existing native/visual regressions. Report actual post-GC heap slope/remaining WASM capacity and hardware/device limits; keep functional/visual GO separate from a narrower GL bookkeeping-retention verdict. No new game features or automatic reload.

## New exact game snapshots (local QA only)
The original V7 seven-file guard above remains unchanged. A newer gameplay export may use the separate `transform_locked_candidate.py` only with an explicit 7-file raw export lock, its independently recorded SHA256, exact runtime source/tree, and the same prior engine JS/WASM/icon/worklet hashes. The reviewed sparse helper and patched engine JS must still reproduce b9a43d4b exactly. PCK and HTML are the only new game-dependent files admitted by an explicit lock. `stage-test` reuses the pinned prior V7 lossless compressed engine, verifies every prior and candidate artifact, uses unique current runtime/patch aliases for the JS, WASM, changed PCK and worker, and marks every output test_only=true. There is intentionally no deployment flag or public publication by this script.

```sh
python tools/web_memory/transform_locked_candidate.py transform <raw> <new-patched> <raw-lock.json> <expected-lock-sha256>
python tools/web_memory/transform_locked_candidate.py stage-test <raw> <patched> <prior-v7-dist> <standalone-wiki> <new-local-site> <raw-lock.json> <expected-lock-sha256> <transform-source-sha>
python tools/web_memory/test_transform_locked_candidate.py <raw> <patched> <prior-v7-dist> <standalone-wiki> <local-site> <raw-lock.json> <expected-lock-sha256> <transform-source-sha>
```
