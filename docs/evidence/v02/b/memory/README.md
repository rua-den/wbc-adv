# V0.2B memory diagnostic — functional GO, Web leak-free HOLD

**Exact existing runtime:** a9214183d4df08011a263acb4c3e995c96a2c04f; actual Web PCK SHA256 abd107e57428aaa2c5f28bbb114410e0ccf339bf8d39d5a5ae08e02601856791. Godot 4.8, Chrome Headless Shell 159.0.8154.112, ANGLE Vulkan SwiftShader, emulated touch 390×844 DPR3, adaptive 585×1040 after warmup. Isolated origin and disclosed Stage02I rank1 balanced fixture (wallet5); no real user save touched.

The earlier literal 60-minute ×1 soak and scoped gameplay/visual DOD remain PASS. New evidence **does not establish leak-free Web operation**: post-forced-GC JS retained capacity grows, with one concrete ownership path in the generated engine's GL bookkeeping. It is **not evidence of a live GPU-resource leak**, persistent Battle/UI object accumulation, or a physical-device limit.

## 1. Exact six-cycle browser replay and reload

Six natural full Stage02I wins at ×4, then seventh run active W1, in **950.538 actual wall seconds**. Start plus two speed taps; no later game inputs. Wallet5→50→85→120→155→190→225; 60 paid waves, 67 ordered observations (7 run starts +60 paid waves), no skipped or duplicated receipt, stage/tier unchanged, errors0. A same-origin cold document reload returns Home with wallet225 and run8/paid0 unchanged.

Matched active W1 checkpoints, MiB (2^20 B):

| Full clears | JS after forced GC | WASM Memory capacity | Renderer PSS | GPU-process PSS | DOM / listeners |
|---:|---:|---:|---:|---:|---:|
| 0 | 8.412 | 55.375 | 278.357 | 162.053 | 45 / 65 |
| 1 | 9.804 | 55.375 | 214.096 | 165.727 | 45 / 65 |
| 2 | 11.348 | 55.375 | 216.704 | 158.736 | 45 / 65 |
| 3 | 12.828 | 55.375 | 203.393 | 156.307 | 45 / 65 |
| 4 | 12.824 | 66.500 | 200.530 | 151.557 | 45 / 65 |
| 5 | 15.035 | 66.500 | 197.878 | 151.386 | 45 / 65 |
| 6 | 15.039 | 66.500 | 195.073 | 150.129 | 45 / 65 |

Post-GC JS +6.627 MiB. One unshared WASM Memory capacity steps up from 55.375 to 66.500 MiB and remains there through cycle6. Capacity != live allocations; the WASM increase is not attributed to the GL arrays. Cold reload after GC: JS7.612 MiB, WASM55.375, DOM40/listeners52. Serialized profile345–348 B; renderer/GPU-process PSS declines, not proof of absence of every leak or of physical GPU performance. Software rAF opportunities across full intervals46.318–47.993/s, p95≈33ms/p99≈50ms, not display FPS and not an isolated comparative benchmark.

## 2. Polling control and sparse real-game replay

Blank page with the same read-only profile expression: 990 Playwright reads add only 0.095 MiB post-GC (warmup); 990 direct CDP reads flat612,160 B. Separate exact game with only **17** extra sparse CDP profile checks, no continuous poll/rAF observer: 3 natural ×4 wins and same-stage replay in476.464s, wallet5→120, errors/violations0. Post-GC JS **8.352→9.271→10.260→11.236 MiB**, one55.375 MiB WASM capacity, DOM45/listeners65. Continuous QA polling alone cannot explain the retained growth.

## 3. Confirmed GL table retained-capacity ownership

Independent QA collected three phase-matched W1 post-GC heap snapshots in a single separate exact session (two full wins, next W1 at327.404s). OC parsed the original three heap snapshots again and independently verified the same owning context/GL object/array IDs, every indexed element count, non-null live handle count and backing self-size below. OC also matched the exact generated index.js SHA256 c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16 and allocator/deletion fragments.

| Table | Allocated indexed slots (including null) | Non-null live WebGL handles | Backing bytes |
|---|---|---|---|
| GL.buffers | 1,580→55,376→106,146 | 49→51→49 | 7,812→305,208→457,876 |
| GL.vaos | 1,579→55,375→106,145 | 19→20→19 | 7,812→305,208→457,876 |
| GL.syncs | 1,581→55,378→106,147 | 4→4→4 | 7,812→305,208→457,876 |

Retainer path: context variable GL → same GL object → Array → internal (object elements) backing. Global GL ID counter1,581→55,378→106,147. Three backing stores alone retain +892,188 B after replay1, +1,350,192 B total after replay2. During this route JS post-GC measured8,740,932→9,717,636→10,078,616 B; snapshot/native accounting is not identical. Live native WebGL Buffer50→52→50, VAO21→22→21, Sync4→4→4; other major GL classes stable.

The exact generated Emscripten bridge increments a global handle ID, null-fills each table up to that ID, and deletion releases the WebGL object then sets the slot null without reclaiming dense historical index capacity. Transient handles churn while live counts remain approximately flat. This establishes a dominant retained bookkeeping-capacity path, **not a proven accumulation of unreleased GPU objects** or a diagnosis of every JS/WASM allocation. No claim about why each native renderer call occurs without further profiling.

## 4. Native scene lifecycle check — PASS 28/28

Exact Godot main scene headless, accelerated simulated combat delta and real monotonic perk/replay waits: 3 wins in72.023s wall. Weakrefs to all 3 superseded Battle objects and 7 closed modal objects dead by replay; orphans0, tree24/resources17, each current Battle signal connected once. Object count corrected only for QA-retained weakrefs: 1632→1633→1633→1633; static engine allocation ~51.93→52.96 MiB, effectively plateaus after warmup. This supports normal native scene ownership, not Web engine internals or graphical/device performance.

## 5. Recommended bounded follow-up (not implemented)

- Keep current functional/visual GO and Site V6 unchanged. Treat Web leak-free certification as HOLD, physical Windows/Android/iOS/GPU and actual device OS lifecycle NOT_RUN.
- First investigate a source-level Emscripten/Godot Web template handle-table repair (bounded sparse table or validated freed-ID reuse with GL object lifecycle/stale-handle semantics) **or measure and reduce actual renderer resource churn**. Avoid hand-editing minified generated JS or refactoring combat/save. New engine/template mitigation requires owner authorization, exact artifact provenance and real tests.
- Acceptance: repeat matched 6×4 and literal 60min×1 exact game, post-GC JS, GL slot/backing capacity and live handles, native weakrefs, no duplicate/missing receipts, reload/save/visual and matched pacing regression. Do not call it leak-free merely because a shorter sample passes. Until a repair is tested, a manual page reload was observed to reclaim runtime memory without losing persisted receipt/wallet; the active wave is not restored. No forced/automatic reload change.

## Bounded evidence set

[Raw primary route](raw/memory-progress.json) · [Primary event log](raw/memory-run.txt) · [Polling and sparse control](raw/control-progress.json) · [Heap snapshot route](raw/classes-progress.json) · [Heap ownership analysis](raw/heap_class_analysis.json) · [Native lifecycle log](raw/native-run.txt) · [Selected file SHA256s](raw/SHA256SUMS).

All original QA artifact hashes verified before selecting this bounded evidence set. Three original large snapshots retained separately, SHA256: first f31e95363e4357f4ae99ee7c7fe79965e4dd6144f55d9eaaabed8edd19bf022c; second 1b5027023574a1cbf56a1c479dd6019cc7fe5c734ac181e0d1bfce33dd1ca077; third 4e9ca72460d1b5b51fabf299a91940d498cb59f75007dfdb3413f07196c8a0ad. They are not committed (about54 MiB); bounded raw measurements/derived counts suffice for this receipt. Independent QA report hash abcb210cbe5463344b36016c809810ed3a05bbab03bb0699682f6943a5ad38d6. This is documentation only; no production change, rebuild or deploy.

## Subsequent authorized mitigation

See the [separate exact source and primary repair evidence](../memory-fix/README.md). The historical baseline observations above are unchanged; the repair is a scoped GL bookkeeping mitigation, not a general Web leak-free certification.
