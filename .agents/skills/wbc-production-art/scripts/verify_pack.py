#!/usr/bin/env python3
"""Verify WBC art intake manifest. Requires Pillow; does not edit images."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image

def req(ok, msg):
    if not ok:
        raise ValueError(msg)

def verify(root, manifest):
    data = json.loads(manifest.read_text(encoding="utf-8"))
    req(data["version"] == 1, "unsupported manifest version")
    req((root / "assets/source/.gdignore").is_file(), "raw source import not excluded")
    req(bool(data["assets"]), "empty batch")
    ids, paths, records = set(), set(), {}
    for item in data["assets"]:
        ident = item["id"]
        rel = Path(item["path"])
        p = (root / rel).resolve()
        req(p.is_relative_to(root) and p.is_file(), f"{ident}: missing/unsafe path")
        req(ident not in ids and rel not in paths, f"{ident}: duplicate id/path")
        ids.add(ident); paths.add(rel); records[ident]=item
        req(hashlib.sha256(p.read_bytes()).hexdigest() == item["sha256"], f"{ident}: hash")
        req(item.get("usage") in ("concept", "runtime"), f"{ident}: usage")
        if item["usage"] == "concept":
            req(rel.is_relative_to(Path("assets/source")), f"{ident}: concept must be excluded from runtime")
            req(bool(item.get("prompt")) and bool(item.get("references")), f"{ident}: missing provenance")
            for ref in item["references"]:
                refpath=(root/ref).resolve()
                req(refpath.is_relative_to(root) and refpath.is_file(), f"{ident}: missing/unsafe reference")
        else:
            req(not rel.is_relative_to(Path("assets/source")), f"{ident}: runtime cannot be hidden source")
        with Image.open(p) as raw:
            req(raw.format == "PNG" and list(raw.size) == item["size"], f"{ident}: PNG dimensions")
            im = raw.convert("RGBA")
        alpha = im.getchannel("A")
        typ = item["type"]
        if typ in ("arena", "arena_master"):
            req(alpha.getextrema() == (255,255), f"{ident}: opaque arena")
            if typ == "arena":
                req(im.size == (360,440), f"{ident}: arena size")
        elif typ == "concept_sheet":
            req(alpha.getextrema()[0] == 0 and alpha.getextrema()[1] >= 192, f"{ident}: alpha")
            for x,y,w,h in item["regions"]:
                req(x>=0 and y>=0 and w>0 and h>0 and x+w<=im.width and y+h<=im.height, f"{ident}: invalid region")
                tile=alpha.crop((x,y,x+w,y+h))
                b=tile.point(lambda a: 255 if a>=192 else 0).getbbox()
                req(b is not None and min(b[0],b[1],w-b[2],h-b[3])>=1, f"{ident}: empty/clipped concept region")
        elif typ == "actor":
            t = item["cell"]
            req(t in (32,48,64) and im.size == (4*t,2*t), f"{ident}: atlas dimensions")
            req(item["pivot"] == [t//2,t-2], f"{ident}: pivot")
            req(set(i for i,n in enumerate(alpha.histogram()) if n) == {0,255}, f"{ident}: binary alpha")
            seen=set()
            for i in range(8):
                row,col=divmod(i,4)
                tile=im.crop((col*t,row*t,(col+1)*t,(row+1)*t))
                b=tile.getchannel("A").getbbox()
                req(b is not None and min(b[0],b[1],t-b[2],t-b[3])>=1, f"{ident}: empty/clipped frame {i}")
                req(b[3] == t-1, f"{ident}: contact baseline {i}")
                req(list(b) == item["frames"][i]["packed_bounds"], f"{ident}: bounds {i}")
                seen.add(hashlib.sha256(tile.tobytes()).hexdigest())
            req(len(seen)==8, f"{ident}: cloned frames")
        elif typ in ("portrait", "vfx"):
            t, cols, rows = item["cell"],item["cols"],item["rows"]
            req(t>0 and cols>0 and rows>0 and im.size==(cols*t,rows*t), f"{ident}: atlas grid")
            req(set(i for i,n in enumerate(alpha.histogram()) if n)=={0,255}, f"{ident}: binary alpha")
            seen=set()
            for i in range(cols*rows):
                r,c=divmod(i,cols); tile=im.crop((c*t,r*t,(c+1)*t,(r+1)*t))
                b=tile.getchannel("A").getbbox()
                req(b and min(b[0],b[1],t-b[2],t-b[3])>=1, f"{ident}: empty/clipped atlas cell {i}")
                seen.add(hashlib.sha256(tile.tobytes()).hexdigest())
            req(len(seen)==cols*rows, f"{ident}: cloned cells")
        elif typ == "pose_master":
            req(alpha.getextrema()[0]==0 and alpha.getextrema()[1]>=192, f"{ident}: source alpha")
            req(abs(im.width/im.height-2)<.12, f"{ident}: 4x2 source aspect")
        else:
            raise ValueError(f"{ident}: unknown type {typ}")
    for item in data["assets"]:
        if item["usage"] == "runtime":
            source=records.get(item.get("source_id"))
            req(source is not None and source["usage"]=="concept", f"{item['id']}: missing source lock")
            if item["type"]=="actor":
                req(source["type"]=="pose_master", f"{item['id']}: actor requires pose source")
                sw,sh=source["size"]
                req(len(item["frames"])==8, f"{item['id']}: frame count")
                for i,f in enumerate(item["frames"]):
                    x,y,w,h=f["source_rect"]
                    req(f["index"]==i and x>=0 and y>=0 and w>0 and h>0 and x+w<=sw and y+h<=sh, f"{item['id']}: source frame {i}")
    print(f"PASS | {manifest.name} | {len(ids)} PNG records | structural asset QA only")

if __name__ == "__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("manifest", type=Path)
    ap.add_argument("--root", type=Path, default=Path.cwd())
    args=ap.parse_args(); verify(args.root.resolve(), args.manifest.resolve())
