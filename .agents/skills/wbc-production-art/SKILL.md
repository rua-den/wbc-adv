---
name: wbc-production-art
description: >-
  Generate, extend, pack and validate original WBC Adventure pixel art: immune-cell heroes, microbes, bosses, arenas, UI portraits, VFX and gameplay animation atlases. Use for any WBC-ADV art generation, art import, visual refresh, monster skin, or new stage art.
---

# WBC production art

## Workflow (required)
1. Work in rua-den/wbc-adv. Read root AGENTS.md, docs/INTERFACES.md, and [art direction](references/art-direction.md). Inspect actual R01 PNGs and native sprites before prompting. Never use unrelated game references.
2. Define the asset list, IDs, existing vs new mechanics, stage geometry, and intended usage before generating. Use ImageGen with the relevant R01 master/register as an image reference. Prompt explicitly for clean alpha or an opaque arena, grid registration, distinct silhouettes, exact frame order and right-facing poses. One concept sheet may contain several enemies; generate combat pose sheets separately.
3. Keep the exact raw generated PNGs under assets/source/art_rNN/ (already excluded by .gdignore). Record actual prompts, reference paths, SHA256, source rectangles, target role and concept/runtime status. Never overwrite previous source locks. Reject misregistered or clipped masters; no nearest-neighbor duplicate frames, redrawn substitutes, recolors posing as new art, or procedurally invented motion.
4. Pack only approved/technically valid assets into assets/art_rNN/ with nearest filtering. For existing combat sprite contracts use 4x2 authored pose atlas: `python .agents/skills/wbc-production-art/scripts/pack_actor.py MASTER.png OUT.png --cell 32 --report frame-report.json`. Read report and view output at 1x and magnified; reject drifting identity, poor pose differences, inconsistent baseline, and wrong facing. Use 48px or 64px for existing large/boss roles. Treat a static concept as a portrait/reference only, not a combat atlas.
5. Verify the new batch using `python .agents/skills/wbc-production-art/scripts/verify_pack.py assets/source/art_rNN/manifest.json`. Use manifest examples in assets/source/art_r02. Run the original asset verifiers and new tests after an import; do not weaken historic checks.
6. For runtime changes, keep gameplay authority in combat. Art-only variants may deterministically select an atlas by actor ID, never change stats, hitboxes, waves, RNG or receipts. Existing stage geometry stays fixed; new stage concepts require a separately approved gameplay design. Preserve atlas draw costs, 360x440 field, Web/mobile targets and compatibility renderer.
7. Run Godot 4.8 headless import, targeted UI/entrypoint and combat regression as applicable. Inspect actual native view when possible; label file QA, runtime checks and device FPS separately. Never claim image concepts or structural checks are gameplay screenshots. Commit and push main only after scope-relevant QA, via authorized non-force transport; no public deployment without explicit permission.

For source generation use the image tool; the included scripts only normalize and verify supplied art. If no ImageGen access, report BLOCKED; do not create substitute visuals.
