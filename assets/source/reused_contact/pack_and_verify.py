#!/usr/bin/env python3
"""Repack and verify six genuine, owner-authorized VOID/OverDogs contact poses."""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ATLAS = ROOT / "assets/vfx/reused_contact.png"
MANIFEST = ROOT / "assets/vfx/reused_contact.json"

# No imported rendering/combat code. Source files are byte-exact upstream
# registered atlases (not the unretained high-resolution generation masters).
SOURCES = {
    "gloves": {
        "path": "assets/source/reused_contact/void_gloves.png",
        "size": [384, 128],
        "bytes": 11962,
        "sha256": "8b60c66b3335d94752d9eac55bcde28c3c9e7512c8407e93fa55a672bb2a619d",
        "git_blob": "2396fec0e8a06a7b6a0d0ed14241d694048a39a5",
        "void_ref": "6b78c323440d645c3d671799d26b3daa85440afa",
        "void_path": "assets/vfx/w2_active/gloves.png",
        "void_provenance": "docs/visual/art_candidates/vfx_gloves_active/r01/PROVENANCE.md",
        "void_manifest": "docs/visual/art_candidates/vfx_gloves_active/r01/manifest.json",
        "overdogs_ref": "c856a29681ec9b20d2482e71e0a7ec44ace81215",
        "overdogs_path": "game/assets/vfx/void_gloves_contact.png",
        "overdogs_provenance": "game/assets/SOURCES.md",
        "source_frames": [0, 1, 2],
        "source_durations_ms": [40, 80, 80],
    },
    "wand": {
        "path": "assets/source/reused_contact/void_wand.png",
        "size": [1152, 128],
        "bytes": 55213,
        "sha256": "4b1641475ae0f0cc3739f093a22890f04f66a5a6300088c741d901584d1f2583",
        "git_blob": "d5013dab78136035f5f0f4144358c2deaff4baf0",
        "void_ref": "6b78c323440d645c3d671799d26b3daa85440afa",
        "void_path": "assets/vfx/w2_active/wand.png",
        "void_provenance": "docs/visual/art_candidates/vfx_wand_active/r01/PROVENANCE.md",
        "void_manifest": "docs/visual/art_candidates/vfx_wand_active/r01/manifest.json",
        "source_frames": [6, 7, 8],
        "source_durations_ms": [60, 120, 140],
    },
}
TRACKS = [
    ("close_hit", "gloves",
     ["20695b", "398d7e", "57b69d", "83d1b6", "b2e4ce", "d9f4e1", "f4fff2"]),
    ("energy_hit", "wand",
     ["51356b", "76509b", "9d6bbf", "ba8dda", "d7b4ec", "e8d5f7", "f7efff"]),
]
THRESHOLDS = [55, 95, 135, 175, 215, 245]
ALPHA_THRESHOLD = 64
RUNTIME_DURATIONS_MS = [40, 80, 80]
CELL = 32


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def ensure(ok, reason):
    if not ok:
        raise ValueError(reason)


def expected():
    ensure((ROOT / "assets/source/.gdignore").is_file(), "source archive must stay outside Godot import")
    originals = {}
    for key, spec in SOURCES.items():
        raw = (ROOT / spec["path"]).read_bytes()
        ensure(len(raw) == spec["bytes"] and digest(raw) == spec["sha256"], key + " source SHA/size")
        blob = hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
        ensure(blob == spec["git_blob"], key + " git blob")
        with Image.open(ROOT / spec["path"]) as image:
            ensure(image.format == "PNG" and list(image.size) == spec["size"], key + " original dimensions")
            image.verify()
        originals[key] = Image.open(ROOT / spec["path"]).convert("RGBA")
    out = Image.new("RGBA", (3 * CELL, 2 * CELL))
    tracks = []
    hashes = set()
    for row, (track, source_id, palette_hex) in enumerate(TRACKS):
        spec = SOURCES[source_id]
        durations = RUNTIME_DURATIONS_MS
        palette = [tuple(bytes.fromhex(h)) for h in palette_hex]
        frames = []
        for col, idx in enumerate(spec["source_frames"]):
            # Crop the exact registered cell; never crop/recenter the
            # animation envelope per pose. [64,64] -> [16,16].
            rect = [128 * idx, 0, 128, 128]
            src = originals[source_id].crop((rect[0], 0, rect[0] + 128, 128))
            # PIL RGBA BOX downsamples with alpha weighting. Discard low
            # coverage; quantize the surviving original luminance.
            mini = src.resize((CELL, CELL), Image.Resampling.BOX)
            pixels = []
            for r, g, b, a in zip(*[iter(mini.tobytes())] * 4):
                if a < ALPHA_THRESHOLD:
                    pixels.append((0, 0, 0, 0))
                else:
                    luma = (299 * r + 587 * g + 114 * b) // 1000
                    bin_no = sum(luma >= x for x in THRESHOLDS)
                    pixels.append((*palette[bin_no], 255))
            frame = Image.new("RGBA", (CELL, CELL))
            frame.putdata(pixels)
            a = frame.getchannel("A")
            ensure(a.getextrema() == (0, 255) and set(a.tobytes()) == {0,255}, "binary alpha")
            bounds = a.getbbox()
            ensure(bounds is not None, track + " empty frame")
            x0, y0, x1, y1 = bounds
            ensure(min(x0,y0,CELL-x1,CELL-y1) >= 1, track + " clipped transparent gutter")
            rgba_sha = digest(frame.tobytes())
            ensure(rgba_sha not in hashes, "duplicated pose")
            hashes.add(rgba_sha)
            out.paste(frame, (col * CELL, row * CELL))
            frames.append({
                "frame": col,
                "source_cell_xywh": rect,
                "packed_cell_xywh": [col * CELL, row * CELL, CELL, CELL],
                "packed_bounds_xywh": [x0,y0,x1-x0,y1-y0],
                "opaque_px": a.histogram()[255],
                "rgba_sha256": rgba_sha,
                "duration_ms": durations[col],
            })
        tracks.append({
            "id": track,
            "row": row,
            "source_id": source_id,
            "durations_ms": durations,
            "palette": ["#" + h for h in palette_hex],
            "frames": frames,
        })
    ensure(len(hashes) == 6, "six distinct contact frames")
    manifest = {
        "schema_version": 1,
        "texture": "res://assets/vfx/reused_contact.png",
        "frame_width": CELL,
        "frame_height": CELL,
        "cols": 3,
        "rows": 2,
        "pivot": [16,16],
        "filter": "nearest",
        "playback": "Two independent centered 200ms one-shots. No persistent aura or damage authority.",
        "source_rights_scope": "Owner explicitly requested reuse of their VOID/OverDogs first-party ImageGen VFX in WBC on 2026-12-29. No third-party pixels per source provenance; no commercial rights determination or open-source license asserted.",
        "sources": SOURCES,
        "transform": {
            "source_pivot": [64,64],
            "resize": "uniform 1:4 entire registered cell, alpha-weighted BOX",
            "alpha_threshold": ALPHA_THRESHOLD,
            "alpha_levels": [0,255],
            "luma_weights": [299,587,114],
            "luma_thresholds": THRESHOLDS,
            "runtime_durations_ms": RUNTIME_DURATIONS_MS,
            "timing_note": "Gloves retain original 40/80/80ms. Wand source 60/120/140ms is compressed to 40/80/80ms for WBC readability and performance.",
            "no_pose_synthesis": True,
        },
        "tracks": tracks,
        "rgba_sha256": digest(out.tobytes())
    }
    return out, manifest


def save_preview(out, file):
    # Asset-only comparison plate, not a simulated viewport or gameplay claim.
    bg = Image.new("RGB", (568, 282), "#15202c")
    draw = ImageDraw.Draw(bg)
    font = ImageFont.load_default(size=15)
    tiny = ImageFont.load_default(size=11)
    draw.text((12,10), "WBC contact atlas: original VOID/OverDogs poses", font=font, fill="#edf7f2")
    draw.text((12,37), "1x native size; 3x nearest inspection. Not a game screenshot.", font=tiny, fill="#b5c5d3")
    for row, name in enumerate(("Close hit", "Energy hit / ward")):
        y = 61 + row*106
        draw.text((12,y+1), name, font=tiny, fill="#c7e9df")
        for i in range(3):
            sprite=out.crop((i*CELL,row*CELL,(i+1)*CELL,(row+1)*CELL))
            for x,scale in [(130+i*39,1),(252+i*104,3)]:
                side=CELL*scale
                draw.rectangle((x,y,x+side-1,y+side-1), fill="#351d3b" if row==0 else "#17283b")
                p=sprite.resize((side,side),Image.Resampling.NEAREST)
                bg.paste(p,(x,y),p)
        draw.text((130,y+37), "40 / 80 / 80 ms", font=tiny, fill="#b5c5d3")
    bg.save(file)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", action="store_true", help="explicitly write deterministic atlas and manifest")
    parser.add_argument("--preview", type=Path, help="asset-only preview grid")
    args = parser.parse_args()
    image, manifest = expected()
    if args.pack:
        image.save(ATLAS, optimize=True)
    raw = ATLAS.read_bytes()
    manifest["png_sha256"] = digest(raw)
    manifest["png_bytes"] = len(raw)
    with Image.open(ATLAS) as actual:
        ensure(actual.format == "PNG" and actual.size == (96,64), "runtime PNG geometry")
        ensure(actual.convert("RGBA").tobytes() == image.tobytes(), "repacking original sources differs from runtime")
    with Image.open(ATLAS) as packed:
        packed.verify()
    if args.pack:
        MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    ensure(json.loads(MANIFEST.read_text(encoding="utf-8")) == manifest, "manifest differs from exact source and packed output")
    if args.preview:
        save_preview(image,args.preview)
    print("PASS | 2 byte-verified original source atlases; 6 unique original contact poses; 3x2 32px cells; centered pivot; binary alpha; transparent gutters; deterministic decoded pixels")
    print(f"{len(raw)} bytes; atlas SHA-256 {digest(raw)}")

if __name__ == "__main__":
    main()
