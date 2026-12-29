# V0.3A contact VFX reuse

The owner explicitly requested reuse of VOID REBIRTH and OverDogs combat VFX in WBC while keeping WBC's general design. These two upstream first-party ImageGen sprite sheets contain independently authored poses, not procedural substitutes. The originals copied here are the **exact upstream registered atlas PNG bytes**, not the underlying high-resolution generation masters. The existing source provenance says those masters were retained outside the candidates, with no third-party pixels. No commercial rights determination or blanket licensing/release certification is asserted. No code, shaders, character art, audio, or third-party assets from either game are reused.

## Source pin

- VOID REBIRTH [main 6b78c323](https://github.com/rua-den/void-rebirth/tree/6b78c323440d645c3d671799d26b3daa85440afa):
  - [gloves.png](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/assets/vfx/w2_active/gloves.png), [registration](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/docs/visual/art_candidates/vfx_gloves_active/r01/manifest.json), [original provenance](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/docs/visual/art_candidates/vfx_gloves_active/r01/PROVENANCE.md). SHA-256 `8b60c66b3335d94752d9eac55bcde28c3c9e7512c8407e93fa55a672bb2a619d`, blob `2396fec0e8a06a7b6a0d0ed14241d694048a39a5`.
  - [wand.png](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/assets/vfx/w2_active/wand.png), [registration](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/docs/visual/art_candidates/vfx_wand_active/r01/manifest.json), [original provenance](https://github.com/rua-den/void-rebirth/blob/6b78c323440d645c3d671799d26b3daa85440afa/docs/visual/art_candidates/vfx_wand_active/r01/PROVENANCE.md). SHA-256 `4b1641475ae0f0cc3739f093a22890f04f66a5a6300088c741d901584d1f2583`, blob `d5013dab78136035f5f0f4144358c2deaff4baf0`.
- OverDogs [main c856a296](https://github.com/rua-den/over-dogs/tree/c856a29681ec9b20d2482e71e0a7ec44ace81215): [void_gloves_contact.png](https://github.com/rua-den/over-dogs/blob/c856a29681ec9b20d2482e71e0a7ec44ace81215/game/assets/vfx/void_gloves_contact.png) is byte-identical to the VOID gloves source above (same blob, SHA, and bytes; verified from both pinned repos). [SOURCE register](https://github.com/rua-den/over-dogs/blob/c856a29681ec9b20d2482e71e0a7ec44ace81215/game/assets/SOURCES.md) explicitly credits rua-den/VOID REBIRTH.
- VOID wand source is not an OverDogs asset. Only its three contact poses are used; flight/release poses are retained in the original source PNG, not packed or rendered.

## Runtime contract

`assets/vfx/reused_contact.png`: 96×64 PNG, a 3×2 grid of 32×32 cells, pivot [16,16], nearest filtering. Row 0 is close hit (gloves); row 1 energy hit (wand). Each one-shot is 40/80/80ms (200ms total). Row 0 retains original timing; row 1 compresses its original 60/120/140ms for the compact WBC battle. These are impact cues driven by existing combat events and not a damage or physics system. Never draw a whole atlas as an effect. The existing 24px WBC projectiles, ward and warnings remain unchanged. Do not use these contact effects as persistent indicators or obscure HP/telegraph readability.

Source normalization crops the registered 128px cells in order, keeps their exact center pivot, downscales every pose by the same 1:4 factor, thresholds coverage to binary alpha and maps source luminance onto a restrained mint/ivory or lavender WBC palette. No pose cloning, replacement pixels, or new generation. Structural checks: coordinate bounds, transparent gutter, 6 distinct frames, recorded source and runtime SHA-256, original Git blob checks, binary alpha, byte count, deterministic packed RGBA reconstruction. See `assets/vfx/reused_contact.json`.

The raw source PNGs and the asset-only preview are excluded from Godot import by the existing parent `.gdignore`. The preview is not gameplay evidence. File packing PASS does not certify real combat visual quality, device performance, human acceptance, or release.

## Recheck

Python 3 and Pillow:
```sh
python assets/source/reused_contact/pack_and_verify.py
python assets/source/verify_art.py
python assets/source/stage02/pack_and_verify.py
```

Explicit reproducible re-pack: `python assets/source/reused_contact/pack_and_verify.py --pack --preview assets/source/reused_contact/ASSET_PREVIEW.png`. Verification reconstructs and compares the full decoded RGBA pixel data, verifies source and packed PNG integrity, and compares the exact manifest against the checked-in PNG bytes. PNG encoding may differ across Pillow/zlib versions; re-pack updates the byte hash and manifest deliberately, never in default verification.
