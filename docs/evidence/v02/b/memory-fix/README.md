# V0.2B Web memory retained-table mitigation (exact runtime, scoped final GO)

Gameplay runtime a9214183d4df08011a263acb4c3e995c96a2c04f unchanged. Transform source local 96ae7b4dac604199b677c635f885936a59c87b95; official generated JS c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16 → patched b9a43d4bb41c8e5a69abd17e3a8e86dc8b99f9b66cfa7a6f9ff5fb8e7a33fafe. Exact official WASM ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0, exact game PCK abd107e57428aaa2c5f28bbb114410e0ccf339bf8d39d5a5ae08e02601856791, HTML/icon/worklets unchanged. No game, save, art, renderer settings, engine WASM or account changes.

## Scope and source
Original [diagnosis](../memory/README.md) showed dense null-filled GL ID table backing retention, not live GPU resource leakage. Actual diagnostic-only instrumented original loader 60s at1×: global counter1437→34859 (+33,422); buffer alloc333→19,897/del280→19,848/live49, VAO177→11,147/del156→11,128/live19, sync49→2,934/del45→2,930/live4; FBO +1 and textures +2 as well. Instrumentation excluded from product and not a comparative FPS measurement.

All 12 GL resource tables share global counter. Source-owned exact version guard [tools/web_memory](../../../../../tools/web_memory/README.md) replaces dense storage with direct Map-backed sparse table methods, compact initialized intervals and logical length, preserves old historical-null/future-hole/invalid-name behavior, allocation/delete/bind/context semantics; ID counter remains monotonic, no stale-ID reuse. Deterministic transformation of exact official loader, all seven original files hash-pinned, initializations12, allocator1, explicit writes6, deletes10, reads45. Null deletion releases Map entry (no per-ID tombstone for normal allocated indices). Valid path should retain one initialized range/table; out-of-order invalid writes preserve actual holes. No blanket engine patch; unknown future templates fail closed.

OC unit4/4 incl 5,000 mixed differential operations/120,000 monotonic IDs, deterministic transformation/tamper all7 inputs and overwrite guard. Independent generated-wrapper real WebGL API differential41/41 each baseline/candidate, all41 observed events identical incl all categories, context register/teardown/actual loss+restore, failure/invalid name semantics, 120k churn. Exact syntax PASS.

## Actual paired performance (not hardware FPS)
Same Chrome159 SwiftShader and actual Stage02 I W1, clean sequential paired sample. Desktop59.919→59.919 rAF opportunities/s, p95/p99 both16.8ms, backing468×832. Mobile390×844 DPR3 42.384→47.620, p95 49.9→33.4ms, p99 50.1→50ms, maximum66.7→83.3ms, backing585×1040 unchanged. Software scoped comparison only, not physical improvement claim.

## Existing regressions
Native canonical556/556 + Stage01 golden10/10 exact, both art verifiers PASS; game PCK unchanged, no rebuild. Actual raw candidate smoke4/4 (WebGL2 boot, Stage02 W1+3, read-only roster, cold save). Exact original V6→patched versioned lossless same-origin wrapper11/11: real original and new W1 +3 each, unchanged full profile, exact patched JS/decoded original WASM and PCK, second-tab lock/takeover/reload no duplicate, wiki exact24 images. Unique versioned loader/SW alias; same origin and storage keys.


## Real six-cycle memory route — scoped GL retention PASS
Independent Chrome159 SwiftShader, actual 390×844 DPR3, 02I rank1, six natural full ×4 cycles (actual Start and initial speed setup only). Exit0 at **968.438 wall seconds**, no receipt violations, browser errors or unsupported observations. 60 actual credited waves, 67 ordered receipt records including initial run and new replay; cumulative wallet5→50→85→120→155→190→225. Actual W10 receipts at159.409/318.035/477.033/640.838/800.689/960.206s; seventh auto replay run8 then cold reload retained the complete wallet/receipt, no duplicate or auto advance.

| Phase-matched W1 after clear | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Post-forced-GC JS bytes | 8,781,912 | 8,877,064 | 8,757,896 | 8,770,620 | 8,765,692 | 8,761,700 | 8,760,912 |
| WASM committed capacity MiB | 55.375 | 55.375 | 55.375 | 55.375 | 66.500 | 66.500 | 66.500 |

Matched JS first→last **−21,000 B** versus prior original six-cycle +6.63MiB. Cold reload JS7,947,080B/WASM55.375MiB, DOM40/listeners52; active W1 DOM45/listeners65 across all seven samples. This is a bounded measured sample, not a proof of every memory path. WASM capacity once increased by11.125MiB and did not contract until reload; that remains separately observed.

OC re-parsed all three original independent CDP heap snapshots. Same GL owner320469; counter1,857→171,685→268,458 (actual snapshot samples, not later direct reads). Despite ~145× historical counter, every one of 12 actual Map backing capacities remained exactly identical; table sizes and extra/range backing below. Hot three Map backings retain only2,412B total, versus prior ever-growing dense historical arrays.

| Handle table | Map backing bytes initial / mid / final | Live entries at matched snapshot start/mid/final |
|---|---:|---:|
| buffers | 1812 / 1812 / 1812 | 49 / 49 / 49 |
| programs | 468 / 468 / 468 | 21 / 21 / 21 |
| framebuffers | 132 / 132 / 132 | 4 / 4 / 4 |
| renderbuffers | 76 / 76 / 76 | 0 / 0 / 0 |
| textures | 916 / 916 / 916 | 38 / 38 / 38 |
| shaders | 916 / 916 / 916 | 42 / 42 / 42 |
| vaos | 468 / 468 / 468 | 19 / 19 / 19 |
| contexts | 76 / 76 / 76 | 1 / 1 / 1 |
| queries | 14356 / 14356 / 14356 | 768 / 768 / 768 |
| samplers | 76 / 76 / 76 | 0 / 0 / 0 |
| transformFeedbacks | 76 / 76 / 76 | 0 / 0 / 0 |
| syncs | 132 / 132 / 132 | 4 / 4 / 4 |

All active tables retained one initialized interval, empty invalid-extra map backing76B; inactive tables had no initialized interval. Historical logical length still increases by design, **not retained allocation**. No numeric handle reuse or alias. This directly verifies elimination of the identified ID high-water dense backing retention across the six actual cycles. No claim of GPU leak, generic leak-free certification, indefinite idle, or physical Windows/mobile device acceptance. Concurrent long-run diagnostic lanes mean long-route rAF is not a clean comparative benchmark; only paired clean pacing above is.

## Actual functional and visual regression
Exact candidate re-ran full actual Web queue-win30/30 (01II receipt +45, independent queued02I receipt +45), queue-loss15/15 (explicit queue preserved), fresh unlock14/14, prepared02II13/13, pre-Start2/2, layout8/8, raw A→patched B same-origin migration6/6 (prior actual 01I win, preserved storage, second tab lock/takeover, 601s offline fixture), all zero browser errors. Combined separate functional checks88/88 (plus independent primary memory route, actual compositor, and OC wrapper11/11; avoid double counting). Actual 360×640 capture, new boss arrival and ground warning visible. Ingress footage77 real source frames, W10 footage110 real source frames; decoded8.433s and11.267s, not a throughput/FPS measurement. Same art and exact PCK. [Ingress](ingress-left.jpg) · [Boss](boss-arrival.jpg) · [Warning](boss-warning.jpg).

## Literal one-hour ×1 gate — PASS (final)
At deployment the independent literal-hour test was still in progress; the historical [primary checkpoint](raw/soak-in-progress.json) remains unchanged. The same exact candidate completed **3600.406 real wall seconds**, exit0, visible 390×844 DPR3 Chrome159 software WebGL2, Stage02 I rank1 balanced, one actual Start and no later input/restart. All 60 minute samples visible and owned. Six actual W10 wins (567.787/1133.886/1697.275/2260.563/2825.117/3389.691s) and four later paid waves, 64 new paid waves and 71 ordered receipt/run transitions, wallet5→50→85→120→155→190→225→237. Final run8 paid4 (HUD W5), same stage/tier, errors0/violations0/unsupported0. OC independently checked every chronological receipt and all four original heap snapshots. [Final actual playfield preview](hour-final-preview.jpg) is the source 1170×2532 compositor PNG resized exactly to 585×1266 and JPEG-encoded for repository size; original SHA256 in [QA original manifest](raw/qa-original-final-sha256s.txt).

| Actual sample | initial W1 | after 3 clears W1 | after 6 clears W1 | final W5 |
|---|---:|---:|---:|---:|
| JS used bytes after forced GC | 8,751,724 | 8,785,480 | 8,786,972 | 8,776,008 |
| GL counter, actual heap snapshot | 1,472 | 685,316 | 1,642,574 | 1,737,805 |
| All 12 Map entry backing bytes | 19,504 | 19,504 | 19,952 | 19,504 |
| Buffer / VAO / sync backing bytes | 1812 / 468 / 132 | 1812 / 468 / 132 | 1812 / 916 / 132 | 1812 / 468 / 132 |
| WASM linear capacity MiB | 55.375 | 66.5 | 95.8125 | 95.8125 |

The same GL owner333681 survived all four actual snapshots. Every active table kept one initialized interval, zero extra entries. The temporary +448B VAO backing at the matched sixth replay was reclaimed at final W5; buffer and sync backing remained constant, and live hot counts stayed bounded (49–53 buffers, 19–21 VAOs, 4 syncs). Post-GC JS after six phase-matched W1 samples +35,248B and final W5 +24,284B; DOM45/listeners65 stable. This completes the measured targeted GL dense bookkeeping retention repair, **not** global leak-free certification.

**Remaining independent memory concern:** one live unshared WASM Memory capacity grew55.375→66.5→79.8125→95.8125MiB. Linear-memory committed capacity/high-water is not a measurement of live allocator blocks; cause not isolated. Treat as separate unresolved native/WASM allocation diagnosis, not proven live allocation leak or evidence that GL retention remains. Broader allocator instrumentation and physical Windows/iGPU/Android/iOS testing require separate future work. No physical-device, background OS, indefinite-run, generic memory-leak-free or GPU memory certification. Initial hour overlapped other QA routes, later isolated; not a clean performance benchmark.

## Live V7 publication identity (unchanged at final hour)
Native Site deployment succeeded 2026-12-28T12:53:41.639173Z, public existing origin https://wbc-adv.milo-5238.chatgpt.site . Source site commit `fbbaf7330539266cbc59b38e0d7919815a561d51`; deployment `appgdep_6b325bc8fbc481918ad9e59ca3c7a49b`; version7. Source repo snapshot `5dada3f90fba3eb042344e87c1ea12f2f59ce2b0` exactly matched local cad6c04 tree6b80afc2. Official archive15 files including hosting manifest; 14 delivery files matched the tested same-origin wrapper other than final provenance metadata. Public HTTPS direct verification: 12/14 files byte-identical; index and wiki HTML differ only by the exact 1114-byte provider-injected challenge script (strip precisely that observed insertion and bytes match). Live versioned patched JS b9a43d4b, worker, original PCK abd107, original decoded WASM ff9a6dd1, both audio worklets and integrity manifests matched SHA. No new runtime build, deployment, gameplay, art, save key or origin change for this final docs-only receipt. The exact raw candidate tested through hour and delivered runtime files are pinned; no claim of an hour played through the public URL or on owner hardware.

## Bounded raw evidence
[Exact patch manifest](raw/WEB_MEMORY_PATCH.json) · [Actual original churn](raw/churn-original.json) · [Independent real GL API differential](raw/semantic-all-tables.json) · [Matched pacing](raw/perf-pair.json) · [Native regression](raw/native-suites.txt) · [Same-origin wrapper migration](raw/site-migration.json) · [Actual six-cycle route](raw/six-x4.json) · [Retained GL heap backing extraction](raw/heap-gl-storage.json) · [Literal hour intermediate checkpoint](raw/soak-in-progress.json) · [Final independent QA](QA_FINAL.md) · [Final compact receipt](raw/SOAK_FINAL.json) · [Final chronological raw hour](raw/hour-progress.json) · [Final actual heap backing extraction](raw/hour-heap-gl-storage.json) · [Live verified delivery](raw/live-v7-delivery.json) · [Direct live verification](raw/live-v7-verified.json) · [Functional capture](raw/visual-capture.json) · [Selected raw and still SHA256s](SHA256SUMS).
The original three six-cycle and four literal-hour large heap snapshots are retained outside Git; each original SHA256 and byte count is recorded in the checked raw heap extraction and route. All original product files, including PCK and decoded WASM, independently hash-verified. No test instrumentation is published.
