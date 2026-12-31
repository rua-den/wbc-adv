# R01 visual lock

Use the original project references, in this priority:
- `assets/source/art_r01/ally_roster_master.png`: five approved ally identities.
- `assets/source/art_r01/enemy_roster_master.png`: hostile palette, outlines and boss shapes.
- `assets/source/art_r01/stage01_master.png`, `stage02_master.png`: arena camera, quiet foreground and membrane borders.
- `assets/source/ANIMATION_REGISTER.png`, `assets/source/stage02/ANIMATION_REGISTER.png`: native pose scale/registration.

## Composition and art style
Fictional microscopic action/idle world, stylized organic silhouettes, no real-world medical claims. Crisp intentional pixel clusters, bold dark plum/navy outlines, limited color palette, single bright focal face/core, clearly separated highlights, restrained glow. No realistic microscopy, human warriors, vector-flat icons masquerading as sprites, blurry gradients, excessive particles, text or baked shadows. Allies use clean ivory/mint/indigo/amber/lilac; enemies use hostile red/orange/violet plus contrasting new green/teal/gold species. Each species must differ by silhouette, locomotion cue and attack cue, not just color.

## Role locks
| ID | Silhouette | Cell |
|---|---|---:|
| neutrophil | two swept ivory fins, teal legs | 32 |
| monocyte | wide pearl shoulder ring, mint guards | 48 |
| lymphocyte | indigo crescent, mint cast pearl | 32 |
| eosinophil | twin amber lobes, splash fins | 32 |
| basophil | lilac canopy, blue tassels | 32 |
| spike | round hostile thorned cell, fast | 32 |
| rod | low three-band armored bacterium | 48 |
| prism | angular floating jewel and central eye | 32 |
| boss | Bastion maroon shell/copper antlers; Nang Chua violet cocoon/spore crown | 64 |

## Technical contract
- Master pose sheet 4 columns × 2 rows, square equal cells, row 1 four independently drawn move/idle keys, row 2 anticipation / windup / contact / recovery. +X facing, mirrorable. Native cells 32/48/64 px; contact pivot [cell/2, cell-2], ≥1 transparent pixel around all frames, binary alpha, eight genuinely distinct pose images. Pin a shared contact baseline and one body scale; no arbitrary per-frame resize.
- R01 portrait atlas: five 64px cells in class order, transparent gutters. Additional portraits may be used by explicit UI binding; no fake battle animation.
- Arena 360×440 opaque, static. Preserve core (180,400); current Stage01 central entrance, Stage02 entrances x=[85,180,275]. Dark middle with very subtle floor texture and brighter organic boundaries; no collision-looking obstruction. New stage art is concept until gameplay and stage routing are approved.
- VFX dedicated atlases only; preserve event-driven timing and cap, no damage authority.
- Record source image/reference paths, actual prompt, native dimensions, hash, kind, usage, frame boxes/pivot and QA. Full PNG master lives under ignored source; only used packed textures go into import/export. Inspect source/packed art at 1x and 2–4x; check against silhouette register. Static bestiary concepts are never accepted as animated sprites.
