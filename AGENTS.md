# WBC ADV agent contract

Approved MVP, one local integration lineage on main in fresh empty repo. No forced pushes, deletion, global tooling installs, external publication, or touching other repos. Remote is empty at kickoff; only push through authorized transport. Preserve exact SHA and local work if transport blocked. OC integrates; agents write isolated lanes, no independent remote branches.

Team:
- gauMilo: reporter, owner-facing results and usage (not a developer).
- OC: integration, architecture contract, acceptance, docs/project configuration.
- Advisor: design and independent scope review.
- Dev Combat: game/combat/, game/data/ (simulation authority).
- Dev UI: game/ui/, game/profile/, web/ (presentation and persistence authority).
- Artist: assets/ (original pixel art, provenance and validation).
- QA: independent isolated tests, screenshots and exact-SHA evidence; no product edits.

Read docs/PLAN.md and docs/INTERFACES.md. Owners may extend interfaces only with OC approval. Test actual entrypoint; report native technical PASS separately from visual review, Web/browser, devices and owner acceptance. Work through reversible blockers yourself; distinguish PASS/FAIL/BLOCKED/NOT_RUN. No fallback assets masquerading as final art.

Version Godot 4.8, renderer Compatibility. Keep scope tiny; no copied VOID game engine.

## Mandatory WBC art skill
For any art generation, monster/stage artwork, sprite/portrait/VFX import, or visual refresh, read and follow `.agents/skills/wbc-production-art/SKILL.md` and its referenced R01 art lock before starting. Validate the actual new batch manifest and keep concept assets separate from runtime. No static concept may replace an animation atlas. Owner has approved main integration after targeted QA; never force push or auto-publish Web.
