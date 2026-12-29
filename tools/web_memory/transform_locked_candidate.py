#!/usr/bin/env python3
"""Continue the exact reviewed V7 GL bridge for a newly frozen game artifact.

The historical V7 transform and its original seven pins are untouched. A new
runtime's raw PCK/HTML are admitted only through an explicit SHA-pinned manifest;
the engine JS/WASM, worklets, icon and transformed JS must still be identical
to the previously reviewed official single-threaded Godot 4.8 export. The
optional staging command is local QA only; it has no publish flag.
"""
from __future__ import annotations

import argparse
import gzip
import json
import re
import shutil
from pathlib import Path

from transform_export import EXPORT_NAMES, SOURCE, sha, replace_exact, transform_js

PATCHED_SHA = "b9a43d4bb41c8e5a69abd17e3a8e86dc8b99f9b66cfa7a6f9ff5fb8e7a33fafe"
V7_DELIVERY_SHA = "5c203889f898bb6c158388477a7d5ce683e785e9289107c4b650984b2e57446d"
V7_SLUG = "a921418-gl-b9a43d4"
NEW_GAME_FILES = {"index.pck", "index.html"}


def _hash(data: bytes) -> dict:
    return {"bytes": len(data), "sha256": sha(data)}


def load_lock(path: Path, expected_sha: str) -> dict:
    data = path.read_bytes()
    if sha(data) != expected_sha:
        raise ValueError("raw export lock SHA mismatch")
    lock = json.loads(data)
    if lock.get("schema") != 1 or not re.fullmatch("[0-9a-f]{40}", lock.get("runtime_source_sha", "")):
        raise ValueError("invalid exact runtime lock")
    if not re.fullmatch("[0-9a-f]{40}", lock.get("runtime_tree_sha", "")):
        raise ValueError("invalid exact runtime tree")
    files = lock.get("raw_files", {})
    if set(files) != set(EXPORT_NAMES):
        raise ValueError("lock must contain exactly the seven raw files")
    for k, v in files.items():
        if not isinstance(v.get("bytes"), int) or v["bytes"] <= 0 or not re.fullmatch("[0-9a-f]{64}", v.get("sha256", "")):
            raise ValueError("invalid file lock: " + k)
        if k not in NEW_GAME_FILES and v["sha256"] != SOURCE[k]:
            raise ValueError("unreviewed engine/template file: " + k)
    return lock


def transform_locked(raw: Path, target: Path, lock_path: Path, lock_sha: str) -> dict:
    if target.exists():
        raise ValueError("refuse to overwrite output")
    lock = load_lock(lock_path, lock_sha)
    for k, expected in lock["raw_files"].items():
        if _hash((raw / k).read_bytes()) != expected:
            raise ValueError("raw file differs from pinned candidate: " + k)
    patched, audit = transform_js((raw / "index.js").read_bytes(),
                                 Path(__file__).with_name("sparse_gl_table.js").read_bytes())
    if sha(patched) != PATCHED_SHA:
        raise ValueError("reviewed patched bridge differs")
    target.mkdir(parents=True)
    for k in EXPORT_NAMES:
        if k == "index.js":
            (target / k).write_bytes(patched)
        else:
            shutil.copyfile(raw / k, target / k)
    result = {"schema": 1, "runtime_source_sha": lock["runtime_source_sha"],
              "runtime_tree_sha": lock["runtime_tree_sha"], "raw_lock_sha256": lock_sha,
              "transform": "sparse-gl-handle-table-v1", "audit": audit,
              "files": {k: _hash((target / k).read_bytes()) for k in EXPORT_NAMES}}
    (target / "WEB_MEMORY_PATCH.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


def stage_for_test(raw: Path, patched: Path, previous: Path, wiki: Path, target: Path,
                   lock_path: Path, lock_sha: str, transform_source: str) -> dict:
    if target.exists():
        raise ValueError("refuse to overwrite delivery")
    if not re.fullmatch("[0-9a-f]{40}", transform_source):
        raise ValueError("invalid transform source commit")
    lock = load_lock(lock_path, lock_sha)
    p = (previous / "DELIVERY_INTEGRITY.json").read_bytes()
    if sha(p) != V7_DELIVERY_SHA:
        raise ValueError("unknown V7 delivery")
    prior = json.loads(p)
    for k, expected in prior["files"].items():
        if _hash((previous / k).read_bytes()) != expected:
            raise ValueError("prior V7 delivery file differs: " + k)
    for k, expected in lock["raw_files"].items():
        if _hash((raw / k).read_bytes()) != expected:
            raise ValueError("raw candidate differs: " + k)
    exact, audit = transform_js((raw / "index.js").read_bytes(),
                                Path(__file__).with_name("sparse_gl_table.js").read_bytes())
    receipt = json.loads((patched / "WEB_MEMORY_PATCH.json").read_bytes())
    if (sha(exact) != PATCHED_SHA or exact != (patched / "index.js").read_bytes()
        or receipt.get("audit") != audit or receipt.get("raw_lock_sha256") != lock_sha
        or receipt.get("runtime_source_sha") != lock["runtime_source_sha"]
        or receipt.get("runtime_tree_sha") != lock["runtime_tree_sha"]):
        raise ValueError("patched bridge/receipt not reproducible")
    for k in EXPORT_NAMES:
        expected = _hash(exact) if k == "index.js" else lock["raw_files"][k]
        if _hash((patched / k).read_bytes()) != expected or receipt["files"][k] != expected:
            raise ValueError("patched delivery file differs: " + k)
    compressed = previous / f"index-{V7_SLUG}.wasm.gz"
    if gzip.decompress(compressed.read_bytes()) != (raw / "index.wasm").read_bytes():
        raise ValueError("compressed official engine differs")
    slug = lock["runtime_source_sha"][:7] + "-gl-" + PATCHED_SHA[:7]
    if slug == V7_SLUG:
        raise ValueError("candidate must use new versioned worker/loader name")
    target.mkdir(parents=True)
    # Version the changed game pack as well as the unchanged bridge/engine.
    # A same-origin browser can keep a previously cached unversioned PCK.
    shutil.copyfile(patched / "index.pck", target / f"index-{slug}.pck")
    shutil.copyfile(patched / "index.png", target / "index.png")
    for k in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"):
        shutil.copyfile(patched / k, target / k.replace("index", "index-" + slug))
    shutil.copyfile(compressed, target / f"index-{slug}.wasm.gz")
    shutil.copyfile(wiki, target / "wiki.html")
    shutil.copyfile(patched / "WEB_MEMORY_PATCH.json", target / "WEB_MEMORY_PATCH.json")
    sw = (previous / f"wbc-wasm-sw-{V7_SLUG}-r2.js").read_text()
    if V7_SLUG not in sw:
        raise ValueError("unknown worker source")
    (target / f"wbc-wasm-sw-{slug}-r2.js").write_text(sw.replace(V7_SLUG, slug))
    prior_html = (previous / "index.html").read_text()
    boot = prior_html[prior_html.index("  async function ensureWasmDelivery() {"):
                      prior_html.index("  async function start() {")].replace(V7_SLUG, slug)
    html = (raw / "index.html").read_text()
    for before, after in [
        ("  async function start() {", boot + "  async function start() {"),
        ("const engine = new Engine", "await ensureWasmDelivery();\n      const engine = new Engine"),
        ('<script src="index.js"></script>', f'<script src="index-{slug}.js"></script>'),
        ('"executable":"index"', f'"executable":"index-{slug}","mainPack":"index-{slug}.pck"'),
        (f'"index.pck":{lock["raw_files"]["index.pck"]["bytes"]}',
         f'"index-{slug}.pck":{lock["raw_files"]["index.pck"]["bytes"]}'),
        (f'"index.wasm":{lock["raw_files"]["index.wasm"]["bytes"]}',
         f'"index-{slug}.wasm":{lock["raw_files"]["index.wasm"]["bytes"]}'),
    ]:
        html = replace_exact(html, before, after)
    (target / "index.html").write_text(html)
    (target / "SOURCE_SHA.txt").write_text(lock["runtime_source_sha"] + "\n")
    (target / "TRANSFORM_SOURCE_SHA.txt").write_text(transform_source + "\n")
    (target / "SHA256SUMS.txt").write_text("".join(
        f"{sha((patched / k).read_bytes())}  {k}\n" for k in sorted(EXPORT_NAMES)))
    out = {"source_runtime_sha": lock["runtime_source_sha"], "source_runtime_tree_sha": lock["runtime_tree_sha"],
           "transform_source_sha": transform_source, "raw_lock_sha256": lock_sha,
           "test_only": True, "delivery_only": "local same-origin QA; not authorized for publication",
           "source_bridge_sha256": SOURCE["index.js"], "patched_bridge_sha256": PATCHED_SHA,
           "decoded_wasm_sha256": SOURCE["index.wasm"], "pck_sha256": lock["raw_files"]["index.pck"]["sha256"],
           "slug": slug, "files": {f.name: _hash(f.read_bytes()) for f in sorted(target.iterdir())}}
    if max(f.stat().st_size for f in target.iterdir()) >= 25 * 1024 * 1024:
        raise ValueError("delivery asset exceeds known static cap")
    (target / "DELIVERY_INTEGRITY.json").write_text(json.dumps(out, indent=2) + "\n")
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    p = parser.add_subparsers(dest="mode", required=True)
    a = p.add_parser("transform")
    a.add_argument("raw", type=Path)
    a.add_argument("target", type=Path)
    a.add_argument("lock", type=Path)
    a.add_argument("lock_sha")
    b = p.add_parser("stage-test")
    for k in ("raw", "patched", "prior_v7", "wiki", "target", "lock"):
        b.add_argument(k, type=Path)
    b.add_argument("lock_sha")
    b.add_argument("transform_source")
    args = parser.parse_args()
    result = (transform_locked(args.raw, args.target, args.lock, args.lock_sha)
              if args.mode == "transform" else
              stage_for_test(args.raw, args.patched, args.prior_v7, args.wiki, args.target,
                             args.lock, args.lock_sha, args.transform_source))
    print(json.dumps(result, indent=2))
