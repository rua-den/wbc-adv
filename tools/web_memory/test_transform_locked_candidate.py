#!/usr/bin/env python3
"""Exact local candidate/export guard regression; no network or publication."""
import argparse
import hashlib
import json
import shutil
import tempfile
from pathlib import Path

from transform_export import EXPORT_NAMES, SOURCE, sha
from transform_locked_candidate import PATCHED_SHA, load_lock, transform_locked, stage_for_test

p=argparse.ArgumentParser()
for k in ("raw","patched","prior_v7","wiki","site_test","lock"):
    p.add_argument(k,type=Path)
p.add_argument("lock_sha")
p.add_argument("transform_source")
args=p.parse_args()
passes=[]
def expect_fail(label,fn):
    try:
        fn()
    except ValueError:
        passes.append(label)
    else:
        raise AssertionError("unexpected acceptance: "+label)

with tempfile.TemporaryDirectory(dir=args.lock.parent) as temp:
    t=Path(temp)
    lock=load_lock(args.lock,args.lock_sha)
    expect_fail("incorrect lock digest",lambda:load_lock(args.lock,"0"*64))
    invalid=dict(lock,raw_files={k:dict(v) for k,v in lock["raw_files"].items()})
    invalid["raw_files"]["index.js"]["sha256"]="0"*64
    f=t/"bad-engine-lock.json"
    f.write_text(json.dumps(invalid))
    expect_fail("new lock cannot admit unreviewed engine",lambda:load_lock(f,sha(f.read_bytes())))
    r=t/"tampered-raw";r.mkdir()
    for k in EXPORT_NAMES:
        if k=="index.pck":
            (r/k).write_bytes((args.raw/k).read_bytes()+b"tampered")
        else:
            (r/k).symlink_to((args.raw/k).resolve())
    expect_fail("tampered PCK",lambda:transform_locked(r,t/"bad-out",args.lock,args.lock_sha))
    (r/"index.pck").unlink()
    (r/"index.pck").symlink_to((args.raw/"index.pck").resolve())
    (r/"index.html").unlink()
    (r/"index.html").write_bytes((args.raw/"index.html").read_bytes()+b"tampered")
    expect_fail("tampered HTML",lambda:transform_locked(r,t/"bad-html",args.lock,args.lock_sha))
    expect_fail("existing output not overwritten",lambda:transform_locked(args.raw,args.patched,args.lock,args.lock_sha))
    exact=t/"exact"
    result=transform_locked(args.raw,exact,args.lock,args.lock_sha)
    assert result["audit"]["patched_js_sha256"]==PATCHED_SHA
    assert all((exact/k).read_bytes()==(args.patched/k).read_bytes() for k in EXPORT_NAMES+("WEB_MEMORY_PATCH.json",))
    passes.append("deterministic exact transform and six preserved raw files")
    previous=t/"bad-prior";previous.mkdir()
    (previous/"DELIVERY_INTEGRITY.json").write_bytes((args.prior_v7/"DELIVERY_INTEGRITY.json").read_bytes()+b" ")
    expect_fail("tampered prior V7 manifest",lambda:stage_for_test(args.raw,args.patched,previous,args.wiki,t/"bad-site",args.lock,args.lock_sha,args.transform_source))
    bad_patch=t/"bad-patch";bad_patch.mkdir()
    for k in EXPORT_NAMES+("WEB_MEMORY_PATCH.json",):
        if k=="index.js":
            (bad_patch/k).write_bytes((args.patched/k).read_bytes()+b"tampered")
        else:
            (bad_patch/k).symlink_to((args.patched/k).resolve())
    expect_fail("tampered patched bridge",lambda:stage_for_test(args.raw,bad_patch,args.prior_v7,args.wiki,t/"bad-site2",args.lock,args.lock_sha,args.transform_source))
    stage=t/"exact-stage"
    staged=stage_for_test(args.raw,args.patched,args.prior_v7,args.wiki,stage,args.lock,args.lock_sha,args.transform_source)
    assert staged["test_only"] is True and staged["slug"]!="a921418-gl-b9a43d4"
    pack_name=f'index-{staged["slug"]}.pck'
    assert not (stage/"index.pck").exists() and (stage/pack_name).read_bytes()==(args.raw/"index.pck").read_bytes()
    assert f'"mainPack":"{pack_name}"' in (stage/"index.html").read_text()
    assert {x.name for x in stage.iterdir()}=={x.name for x in args.site_test.iterdir()}
    assert all(x.read_bytes()==(args.site_test/x.name).read_bytes() for x in stage.iterdir())
    passes.append("deterministic exact stage, unique version alias, local test only")
print(f"Locked candidate transform: {len(passes)}/{len(passes)} PASS")
for k in passes: print("PASS",k)
