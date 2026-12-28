#!/usr/bin/env python3
"""Exact version-guarded sparse WebGL handle table transformation.

No generic minified-JS editing. Only the audited, SHA-pinned Godot 4.8
single-thread export is supported. It rejects a changed engine/PCK/template.
The source-owned helper and explicit, counted replacements are reviewable.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
from pathlib import Path

SOURCE = {
    "index.js": "c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16",
    "index.wasm": "ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0",
    "index.pck": "abd107e57428aaa2c5f28bbb114410e0ccf339bf8d39d5a5ae08e02601856791",
    "index.html": "b984887c6419e3ef465c33a2109b62f6401bb84a5680a43924c41c0e0da70f7b",
    "index.png": "3cb4495c0b98dfbe4b663cbf2b6836473572339beb66d902367893162a70be0e",
    "index.audio.worklet.js": "5b476a9c9ce642c0ee4256436d1bc31d9c38f868aca0f9a8e2a57c18d2dec2a3",
    "index.audio.position.worklet.js": "9563a71ccf01e408b2ca37f5a0c9945a49f03c24971c3c7b88bc0c8f047a74a9",
}
RUNTIME_SHA = "a9214183d4df08011a263acb4c3e995c96a2c04f"
TABLES = (
    "buffers", "programs", "framebuffers", "renderbuffers", "textures",
    "shaders", "vaos", "contexts", "queries", "samplers",
    "transformFeedbacks", "syncs",
)
# Audited direct writes in the exact generated executable.
WRITES = {
    "GL.programs[id]=program": "GL.programs.set(id,program)",
    "GL.shaders[id]=GLctx.createShader(shaderType)": "GL.shaders.set(id,GLctx.createShader(shaderType))",
    "GL.contexts[handle]=context": "GL.contexts.set(handle,context)",
    "GL.syncs[id]=sync": "GL.syncs.set(id,sync)",
    "GL.textures[id]=texture": "GL.textures.set(id,texture)",
    "objectTable[id]=buffer": "objectTable.set(id,buffer)",
}
DELETES = {f"GL.{name}[{'contextHandle' if name == 'contexts' else 'id'}]=null":
           f"GL.{name}.remove({'contextHandle' if name == 'contexts' else 'id'})"
           for name in TABLES if name not in ("samplers", "transformFeedbacks")}
EXPECTED_READS = {
    "buffers": 4, "programs": 10, "framebuffers": 2, "renderbuffers": 3,
    "textures": 7, "shaders": 8, "vaos": 2, "contexts": 6,
    "queries": 1, "samplers": 0, "transformFeedbacks": 0, "syncs": 2,
}
EXPORT_NAMES = (
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.audio.worklet.js", "index.audio.position.worklet.js",
)


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def replace_exact(text: str, old: str, new: str, count: int = 1) -> str:
    n = text.count(old)
    if n != count:
        raise ValueError(f"expected {count} matches, got {n}: {old[:100]}")
    return text.replace(old, new)


def transform_js(original: bytes, helper: bytes) -> tuple[bytes, dict]:
    if sha(original) != SOURCE["index.js"]:
        raise ValueError("unknown generated bridge SHA256; refuse transformation")
    text = original.decode("utf-8")
    old_init = ("var GL={counter:1,buffers:[],programs:[],framebuffers:[],"
                "renderbuffers:[],textures:[],shaders:[],vaos:[],contexts:[],"
                "offscreenCanvases:{},queries:[],samplers:[],transformFeedbacks:[],syncs:[],")
    new_init = old_init
    for table in TABLES:
        new_init = replace_exact(new_init, f",{table}:[],", f",{table}:new WbcSparseGLTable(),")
    text = replace_exact(text, old_init, helper.decode("utf-8") + "\n" + new_init)
    old = "getNewId:table=>{var ret=GL.counter++;for(var i=table.length;i<ret;i++){table[i]=null}return ret}"
    new = "getNewId:table=>{var ret=GL.counter++;table.reserve(ret);return ret}"
    text = replace_exact(text, old, new)
    for before, after in {**WRITES, **DELETES}.items():
        text = replace_exact(text, before, after)
    # Remaining bracket occurrences must all be simple identifier reads.
    actual = {}
    for table in TABLES:
        pattern = re.compile(r"GL\." + table + r"\[([A-Za-z_$][A-Za-z0-9_$]*)\]")
        text, count = pattern.subn(lambda m: f"GL.{table}.get({m.group(1)})", text)
        actual[table] = count
        if count != EXPECTED_READS[table] or f"GL.{table}[" in text:
            raise ValueError(f"unaudited read for {table}: {count}")
    if "objectTable[id]" in text or "table[i]=null" in text:
        raise ValueError("unaudited old table access remains")
    patched = text.encode("utf-8")
    return patched, {"table_initializations": len(TABLES), "allocator": 1,
                     "writes": len(WRITES), "deletions": len(DELETES),
                     "reads_by_table": actual, "original_js_sha256": sha(original),
                     "helper_sha256": sha(helper), "patched_js_sha256": sha(patched)}


def transform_export(source: Path, target: Path) -> dict:
    if target.exists():
        raise ValueError("refuse to overwrite existing output")
    for name in EXPORT_NAMES:
        if not (source / name).is_file():
            raise ValueError(f"missing input {name}")
    for name, expected in SOURCE.items():
        if sha((source / name).read_bytes()) != expected:
            raise ValueError(f"unexpected {name} SHA256; refuse transformation")
    helper = Path(__file__).with_name("sparse_gl_table.js").read_bytes()
    patched, receipt = transform_js((source / "index.js").read_bytes(), helper)
    target.mkdir(parents=True)
    for name in EXPORT_NAMES:
        if name == "index.js":
            (target / name).write_bytes(patched)
        else:
            shutil.copyfile(source / name, target / name)
    result = {"schema": 1, "runtime_source_sha": RUNTIME_SHA,
              "transform": "sparse-gl-handle-table-v1", "audit": receipt,
              "files": {name: {"sha256": sha((target / name).read_bytes()),
                               "bytes": (target / name).stat().st_size}
                        for name in EXPORT_NAMES}}
    for name in EXPORT_NAMES:
        if name != "index.js":
            assert (target / name).read_bytes() == (source / name).read_bytes()
    (target / "WEB_MEMORY_PATCH.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    print(json.dumps(transform_export(args.source, args.target), indent=2))
