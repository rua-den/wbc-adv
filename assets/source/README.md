# WBC ADV art source and acceptance register

This directory is the non-runtime original-art archive; its `.gdignore` prevents Godot from importing the high-resolution masters. The 11 runtime PNGs in `assets/arena.png`, `assets/sprites/`, and `assets/vfx/` total 74,425 source PNG bytes before Godot import. This is not a Web download or GPU memory measurement.

- `SOURCE_LOCK.json` identifies ten unmodified PNG masters, the 11 packed runtime PNGs, SHA-256 digests, byte sizes, image sizes and the map from source to role.
- `PROMPTS.json` records the ten ImageGen requests. No external character or environment image was referenced; no VOID art, rig or runtime code was copied.
- `../sprites/manifest.json` specifies each of the 72 source and packed frame rectangles and the fixed per-actor contact pivot. Source rectangles are xywh; packed bounds are inclusive xMin/yMin/xMax/yMax.
- `../vfx/manifest.json` contains the 12 additional effect frames. `ANIMATION_REGISTER.png` shows the actual packed poses at 1:1, with labels, **not gameplay**.
- `QA.json` is an asset-only report, not evidence that a viewport was rendered or that a person accepted the visuals.

## Art method

The square pilot master has four rows: Mono walk, Mono action, Spike hop, Spike action. Each later actor is its own independent 4×2 ImageGen sheet. Every actor has four authored movement/idle keys and four authored action keys, not translations of a single still. Frame positions may also be normalized during packing. Transparent alpha can look black outside a sprite in a viewer; the gameplay sheets have exactly two alpha levels (0 and 255).

The canvas packing uses the same *kind of checks* that make VOID Asset Studio useful: keep the artist's original, isolate alpha, use equal cells, leave a genuine transparent gutter, pin the contact pivot, and validate the output at target size. This standalone WBC pack does not claim that VOID's local ComfyUI, generative motion synthesis, rig or exporter ran.

Source normalization clustered alpha at threshold 192 for actors, kept the principal 8-connected components and substantial nearby appendages, then computed one constant body scale across the eight frames. Horizontal anchors combine the lower-body mass median and bounding center; a consistent foot/contact baseline and small authored-cycle lift preserve grounding. Nine-sample local coverage was thresholded before a common 32-color indexed RGBA palette per actor. Display with nearest filtering. Effects were separately center-packed in 24-pixel cells with a common per-row scale; the opaque arena was area-resampled to 360×440, then reduced to a restrained 72-color palette.

## Production dimensions and visual intent

| Actor | Cell | Sheet | Readable cue at gameplay size |
|---|---:|---:|---|
| Neutrophil | 32² | 128×64 | Paired swept ivory fins, teal fast-running legs, forward slash |
| Monocyte | 48² | 192×96 | Wide pearl shoulder ring and paired mint guards |
| Lymphocyte | 32² | 128×64 | Tall indigo crescent cape and bright mint cast pearl |
| Eosinophil | 32² | 128×64 | Two amber lobes, peach face and outward splash reach |
| Basophil | 32² | 128×64 | Pale canopy over narrow dangling tassels; opens into a shield |
| Spike | 32² | 128×64 | Round raspberry foe with coral thorns and bright eyes |
| Rod | 48² | 192×96 | Low, long three-band ochre shell and blunt nose |
| Prism | 32² | 128×64 | Ruby kite-shaped silhouette; central eye and angular firing tip |
| Bastion (boss) | 64² | 256×128 | Broad maroon shell, unequal copper antlers, glowing belly and jaw |

The boss reaches a 57×49 opaque-pixel footprint in its action strike. HUD roster portrait = first movement frame from the exact runtime sheet. The arena's bright central destination is at approximately (180,396), aligned to the simulation's (180,400) core. The upper entrance is warmer than the center and gives red Spike less contrast; its thorn profile and hostile HP bar remain the main separation clues. No separate HUD icon set was added.

Shared effects: a 96×72 atlas containing four 24² frames each of mint comet flight, coral thorn flight and violet ward impact. Center pivot (12,12); only flight rows face +X. Effects do not own hits or alter the combat simulation.

## Recheck

From any Python 3 environment with Pillow, run:
```sh
python assets/source/verify_art.py
python assets/source/verify_art.py --report assets/source/QA.json --contact assets/source/ANIMATION_REGISTER.png
```
Validation checks PNG integrity, exact recorded file hashes, ten prompt/source relationships, runtime dimensions, packed/source bounds, binary alpha, gutters, fixed anchors and distinct pose bytes. The source checker does not certify animation smoothness, visual acceptance, phone performance or export behavior. For real captures use the project evidence index, not the animation register.
