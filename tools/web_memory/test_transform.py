#!/usr/bin/env python3
"""Reproduce exact export guard and reject mutated bytes (no writes to input)."""
import argparse
import tempfile
from pathlib import Path
from transform_export import SOURCE, EXPORT_NAMES, transform_export, transform_js, sha

p = argparse.ArgumentParser()
p.add_argument("official_export", type=Path)
source = p.parse_args().official_export
helper = Path(__file__).with_name("sparse_gl_table.js").read_bytes()
original = (source / "index.js").read_bytes()
patched, audit = transform_js(original, helper)
again, other = transform_js(original, helper)
assert patched == again and audit == other
assert audit["table_initializations"] == 12
assert audit["allocator"] == 1 and audit["writes"] == 6 and audit["deletions"] == 10
assert all(n >= 0 for n in audit["reads_by_table"].values())
try:
    transform_js(original + b" ", helper)
    raise AssertionError("changed bridge accepted")
except ValueError:
    pass
with tempfile.TemporaryDirectory() as td:
    target = Path(td) / "output"
    info = transform_export(source, target)
    assert info["audit"] == audit
    assert (target / "index.js").read_bytes() == patched
    for name in EXPORT_NAMES:
        if name != "index.js":
            assert (target / name).read_bytes() == (source / name).read_bytes()
    for k in ("index.wasm", "index.pck"):
        assert sha((target / k).read_bytes()) == SOURCE[k]
    try:
        transform_export(source, target)
        raise AssertionError("existing output overwritten")
    except ValueError:
        pass
    # Alter just a pinned input; all other bytes match.
    bad = Path(td) / "tampered"
    bad.mkdir()
    for name in EXPORT_NAMES:
        (bad / name).symlink_to((source / name).resolve())
    for name in EXPORT_NAMES:
        (bad / name).unlink()
        (bad / name).write_bytes((source / name).read_bytes() + b"x")
        denied = Path(td) / ("denied-" + name)
        try:
            transform_export(bad, denied)
            raise AssertionError("changed engine/game accepted")
        except ValueError:
            assert not denied.exists()
        (bad / name).unlink()
        (bad / name).symlink_to((source / name).resolve())
print("Deterministic exact transform, six unchanged files, all-seven-input tamper and overwrite guards PASS")
