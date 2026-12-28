#!/usr/bin/env python3
"""Build the existing lossless Site delivery with a unique patched JS alias.

Only exact prior V6 delivery + verified transform output; no network or publish.
"""
import argparse
import gzip
import json
import re
import shutil
from pathlib import Path

from transform_export import EXPORT_NAMES, RUNTIME_SHA, SOURCE, sha, replace_exact, transform_js

PRIOR_V6_INTEGRITY_SHA = "fc963febeed22749105e901fe9d22bc16b99b09d7831b73019f9e6bf3f85406e"


def stage(raw: Path, previous: Path, target: Path, transform_source: str,
          repo_snapshot: str | None) -> dict:
    if target.exists():
        raise ValueError("refuse to overwrite staged output")
    if not re.fullmatch("[0-9a-f]{40}", transform_source):
        raise ValueError("invalid transform source SHA")
    if repo_snapshot is not None and not re.fullmatch("[0-9a-f]{40}", repo_snapshot):
        raise ValueError("invalid remote snapshot SHA")
    patch = json.loads((raw / "WEB_MEMORY_PATCH.json").read_text())
    prior_manifest = (previous / "DELIVERY_INTEGRITY.json").read_bytes()
    if sha(prior_manifest) != PRIOR_V6_INTEGRITY_SHA:
        raise ValueError("unknown prior V6 delivery manifest")
    old = json.loads(prior_manifest)
    if patch["runtime_source_sha"] != RUNTIME_SHA or old["source_runtime_sha"] != RUNTIME_SHA:
        raise ValueError("runtime mismatch")
    if patch["audit"]["original_js_sha256"] != SOURCE["index.js"]:
        raise ValueError("unexpected source bridge")
    patched_js_sha = patch["audit"]["patched_js_sha256"]
    for name in EXPORT_NAMES:
        data = (raw / name).read_bytes()
        want = patched_js_sha if name == "index.js" else SOURCE[name]
        if sha(data) != want or patch["files"][name]["sha256"] != want:
            raise ValueError("mismatched transform output: " + name)
    for name, info in old["files"].items():
        data = (previous / name).read_bytes()
        if len(data) != info["bytes"] or sha(data) != info["sha256"]:
            raise ValueError("prior delivery integrity mismatch: " + name)
    old_slug = RUNTIME_SHA[:7]
    previous_bridge = (previous / f"index-{old_slug}.js").read_bytes()
    if sha(previous_bridge) != SOURCE["index.js"]:
        raise ValueError("unexpected prior V6 bridge")
    reproduced, audit = transform_js(previous_bridge, Path(__file__).with_name("sparse_gl_table.js").read_bytes())
    if reproduced != (raw / "index.js").read_bytes() or audit != patch["audit"]:
        raise ValueError("transform output is not reproducible from the reviewed helper")
    compressed = previous / f"index-{old_slug}.wasm.gz"
    if gzip.decompress(compressed.read_bytes()) != (raw / "index.wasm").read_bytes():
        raise ValueError("prior compressed engine differs")
    if (previous / "index.pck").read_bytes() != (raw / "index.pck").read_bytes():
        raise ValueError("prior game pack differs")

    slug = old_slug + "-gl-" + patched_js_sha[:7]
    target.mkdir(parents=True)
    for name in ("index.pck", "index.png"):
        shutil.copyfile(raw / name, target / name)
    for name in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"):
        shutil.copyfile(raw / name, target / name.replace("index", "index-" + slug))
    shutil.copyfile(compressed, target / f"index-{slug}.wasm.gz")
    shutil.copyfile(previous / "wiki.html", target / "wiki.html")
    shutil.copyfile(raw / "WEB_MEMORY_PATCH.json", target / "WEB_MEMORY_PATCH.json")
    sw = (previous / f"wbc-wasm-sw-{old_slug}-r2.js").read_text()
    (target / f"wbc-wasm-sw-{slug}-r2.js").write_text(sw.replace(old_slug, slug))
    old_html = (previous / "index.html").read_text()
    boot = old_html[old_html.index("  async function ensureWasmDelivery() {"):
                    old_html.index("  async function start() {")].replace(old_slug, slug)
    html = (raw / "index.html").read_text()
    for before, after in [
        ("  async function start() {", boot + "  async function start() {"),
        ("const engine = new Engine", "await ensureWasmDelivery();\n      const engine = new Engine"),
        ('<script src="index.js"></script>', f'<script src="index-{slug}.js"></script>'),
        ('"executable":"index"', f'"executable":"index-{slug}","mainPack":"index.pck"'),
        (f'"index.wasm":{(raw / "index.wasm").stat().st_size}',
         f'"index-{slug}.wasm":{(raw / "index.wasm").stat().st_size}'),
    ]:
        html = replace_exact(html, before, after)
    (target / "index.html").write_text(html)
    (target / "SOURCE_SHA.txt").write_text(RUNTIME_SHA + "\n")
    (target / "TRANSFORM_SOURCE_SHA.txt").write_text(transform_source + "\n")
    (target / "SHA256SUMS.txt").write_text("".join(
        f"{sha((raw / name).read_bytes())}  {name}\n" for name in sorted(EXPORT_NAMES)))
    integrity = {
        "source_runtime_sha": RUNTIME_SHA,
        "remote_repo_snapshot": repo_snapshot,
        "transform_source_sha": transform_source,
        "test_only": repo_snapshot is None,
        "delivery_only": "versioned same-origin lossless original WASM/PCK and SHA-guarded sparse GL bridge",
        "source_bridge_sha256": SOURCE["index.js"],
        "patched_bridge_sha256": patched_js_sha,
        "decoded_wasm_sha256": SOURCE["index.wasm"],
        "pck_sha256": SOURCE["index.pck"],
        "slug": slug,
        "files": {f.name: {"bytes": f.stat().st_size, "sha256": sha(f.read_bytes())}
                  for f in sorted(target.iterdir())},
    }
    if max(f.stat().st_size for f in target.iterdir()) >= 25 * 1024 * 1024:
        raise ValueError("static file exceeds known hosting cap")
    (target / "DELIVERY_INTEGRITY.json").write_text(json.dumps(integrity, indent=2) + "\n")
    return integrity


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("previous", type=Path)
    parser.add_argument("target", type=Path)
    parser.add_argument("transform_source_sha")
    parser.add_argument("--repo-snapshot", help="exact verified remote source main; omit for test-only staging")
    args = parser.parse_args()
    print(json.dumps(stage(args.raw, args.previous, args.target,
                           args.transform_source_sha, args.repo_snapshot), indent=2))
