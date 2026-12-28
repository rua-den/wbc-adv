# WBC MVP execution ledger

Reference: Godot 4.8.stable.official.6b1d9928d, Linux cloud.
Remote `rua-den/wbc-adv` empty at kickoff (no refs/commits); connector reports no push privilege, CLI has no GitHub login. Remote push BLOCKED. All changes are in one local main lineage; no public deployment attempted.

## S1 code-only baseline — 069f37f0bf792d13fa9367c4541238970f6ad5b0
- Actual Godot editor import + headless main.tscn startup exit 0, no script errors.
- Combat native slice suite 14/14 PASS (seed 104, 135.05 simulated 1× s; deterministic complete event stream 1× vs 4×, 3 unique wave callbacks and terminal result, bounded snapshots, actual retarget/projectiles).
- Independent QA exact archive main scene: 10/10 PASS, one Start input then 3-wave auto win at t=135.5 simulated 1× s, wallet +6, no tier unlock, no terminal perk, replay Tier I at t=138.75; max 3 live enemies and 1 shot. This is not device performance or visual evidence.
- Owner art pending at this revision. Source-asset visual and rendered gameplay gates NOT_RUN. Native graphical backend unavailable in managed cloud (Xorg UNIX socket permission denied); headless tests remain valid.
- Official Godot 4.8 non-threaded Web template extracted and ZIP CRC verified; isolated template SHA256 db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a. Web build export succeeded on this code-only revision; browser play NOT_RUN.
- HTML wiki draft is source-parity checked; role/wave/stat descriptions use the actual baseline definitions. Asset links resolve as the art lane is integrated.

## S2 staged (NOT yet integrated)
- Combat lane final frozen snapshot: isolated native 14/14 slice regression +44/44 full tests; 10.000s visible auto-perk, base rank0 full win ~559.10s. 108-sample balance matrix Tier I 54/54 tested wins; Tier II rank0 balanced intentionally loses, prepared rank5 defense/alternate support wins 3/3 each. Independent integrated QA pending.
- UI persistence, preset picker and hazard/shield/rally cues in progress. Full artifact and gameplay gate pending.

## Integrated core + pilot — a9378753dff09804ea6a5c1c56e7c20041e85ee6
- Root assembly passed Godot import and five native suites (139 assertions total across suites): slice 14/14, full combat 44/44, profile 45/45, entrypoint slice 12/12, entrypoint full 24/24. Production wave limit stays 3 until complete slice art gate; the full entrypoint test explicitly overrides it to ten in an isolated test profile.
- Combat 1× Tier I duration 559.10 seconds including both perk windows; deterministic 1×/2×/4×; exact 9.999/10.000s boundary; core/team HP unaffected by ATK rank; tier II designed defeatable by prepared roster/preset, not auto-cleared by starter default.
- Code-only Web build QA (069f37f): actual exported engine in official Chrome 159.0.8154.112 on private localhost; real touch Start, W1 +2 credited, portrait resize, one writer across tabs, blocked tab cannot write, takeover/reload do not duplicate. 193 RAF intervals p95 16.8ms in a 3.2s SwiftShader sample; not Android/Windows performance.
- Pilot art revision 1cd783c27434072fa0742d49daa34eae03871959: original 360×440 arena plus Monocyte/Spike atlas (16 source-authored poses); Godot texture import PASS, real WebGL2 screenshot at 360×640 with two actual actors. Scoped pilot readability GO: Mono distinct ivory/teal; Spike clear in central lane, lower contrast on busy warm top. Remaining actors placeholders, overall S1 visual gate still HOLD.
- Correction c9daff6687ebd71731cf52eee75432a2d98e1b18: UI wallet glyph replaced by drawn gem, glyph-safe selected/preset text and wrap; pilot raw masters, manifest and provenance added. UI lane rerun 12/12 slice and 24/24 full PASS; integrated browser/real complete art gate pending.

## S1 runtime art gate — cfd75ca130dec3a084a11d25c991b3a0b0835d28
- Five actual 4×2 actor sheets (40/40 distinct transparent frames), 360×440 arena, all Godot texture imports PASS. Exact native entrypoint 12/12; independent actual native 10/10; independent Chromium Web functional 15/15, no JS/console errors.
- Actual Godot Web screenshot 360×640 [Spike](evidence/s1/spike.png) and [Rod](evidence/s1/rod.png), not a mockup. Scoped visual QA GO: all starter sprites distinguishable by silhouette/color; white Neutrophil smallest at 320px, lower contrast at top rim acknowledged; no fallback actors in S1 field. Browser full run result and physical phone NOT inferred. Original art masters retained, source hashes in assets/source/SHA256SUMS.
- Independent **test-mode wave_limit=10 override** on c9daff6: production real native entrypoint 28/28 PASS, three unattended Tier I cycles (559.75/559.50/559.75 simulated 1× s, real 10s perk timers, wallet25→50→75), fourth auto run remains I, manual II on next round, natural W9 defeat, fallback I. Separate browser QA 15/15 with 601s absence fixture and profile preserved. Not final production config/visual.
- Owner granted connector write permission; verified connector push=true. Normal Git CLI push still fails no HTTPS username/credentials. Approved GitHub connector bootstrap 8020026af523eabc668d40954f2a2d846a932ac2; subsequent fast-forward snapshot commits will record tree equivalence and distinct local/remote SHA, with local history preserved privately. No force push.
