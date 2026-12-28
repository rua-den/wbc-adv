# WBC ADV V0.2B — Stage 02 original art

This directory extends, rather than edits, the original ten-master art archive. Its parent `.gdignore` keeps raw masters and source art QA out of the actual Godot import/export. Both unmodified masters were authored for this stage using OpenAI built-in ImageGen. Existing Stage01 artwork was reviewed for its production style. No prior or external sprites were recolored or copied.

- `arena_master.png`: three dark ingress arches, midnight blue/purple membrane floor, quiet traversable middle, protected luminous cyan-ivory core. This is a decorative arena only; it does not supply navmesh, collision walls, paths or combat authority.
- `boss_master.png`: eight separately authored poses of Nang Chúa. One same violet cocoon, three-spore crown, bright ice-white mantle and root feet. Row 1 alternates movement/idle keys; row 2 compresses, lifts the membrane, thrusts a petal toward +X, recovers.
- `PROMPTS.json`: exact two authored ImageGen briefs.
- `SOURCE_LOCK.json`: SHA-256, size and filenames of original masters and production assets.
- `QA.json`: source-file and atlas checks; `ANIMATION_REGISTER.png`: actual packed frames at 1:1. Neither constitutes gameplay or human/phone acceptance.

Runtime output is exactly `assets/stages/stage02/arena.png` (360×440), `boss.png` (256×128, 64×64 fixed cells, 4 columns × 2 rows, facing +X, contact pivot [32,62]), and `manifest.json`. Existing `assets/vfx/shared.png` is reused; warnings, phase rings, HP and attacks remain separate presentation/combat authority.

## Recheck

From the repository root (Python 3 and Pillow required):

```sh
python assets/source/stage02/pack_and_verify.py
python assets/source/verify_art.py
```

The new verifier checks master and runtime SHA/byte integrity, atlas dimensions/alpha, transparent gutters, eight unique pose bytes and source rectangles, source bounds, pivot and stage contract. It cannot determine running game visibility or gameplay quality. A deliberate regeneration of the packing outputs from the exact raw art is available with Pillow/numpy/scipy:

```sh
python assets/source/stage02/pack_and_verify.py --pack --report
```

Packing only normalizes source alpha/components, rescales the frame group with one constant scale and a common palette, anchors the contact baseline, then stores equal-size cells. The actual raw boss master alpha range is 0–254 (soft source alpha), retained unchanged; opacity threshold 192 isolates the original artwork with final binary alpha 0/255. Arena area-resampling uses a 160-entry palette weighted toward the existing small bright core and rare golden glints so the protected target is not averaged away by the dark floor. It does not synthesize missing poses or replace ImageGen. The independently observed upper ingress alignment, quiet floor, and silhouette contrast are visual acceptance questions for the real game viewport, not just structural file checks.
