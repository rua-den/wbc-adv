#!/usr/bin/env python3
"""Normalize authored 4x2 pose art (ImageMagick + Pillow inspection). Never invent frames."""
import argparse, json, shutil, subprocess, tempfile
from pathlib import Path
from PIL import Image

def req(ok,msg):
    if not ok: raise ValueError(msg)

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("master",type=Path); ap.add_argument("output",type=Path)
    ap.add_argument("--cell",type=int,choices=(32,48,64),required=True)
    ap.add_argument("--report",type=Path,required=True)
    a=ap.parse_args(); t=a.cell
    req(a.master.resolve()!=a.output.resolve(),"never overwrite raw master")
    magick=shutil.which("magick") or shutil.which("convert")
    req(magick,"ImageMagick required")
    def run(*args):
        subprocess.run([magick,*map(str,args)],check=True)
    im=Image.open(a.master).convert("RGBA"); w,h=im.size
    req(abs(w/h-2)<.12,"4x2 square cell aspect required")
    alpha=im.getchannel("A").point(lambda x:255 if x>=192 else 0)
    frames=[]
    for i in range(8):
        row,col=divmod(i,4)
        x0,x1=round(col*w/4),round((col+1)*w/4)
        y0,y1=round(row*h/2),round((row+1)*h/2)
        b=alpha.crop((x0,y0,x1,y1)).getbbox()
        req(b is not None and min(b[0],b[1],x1-x0-b[2],y1-y0-b[3])>=4,f"empty/clipped source frame {i}")
        x,y,r,bt=b
        frames.append({"index":i,"source_rect":[x+x0,y+y0,r-x,bt-y],"track":"move" if i<4 else "action"})
    # Retain one scale across all eight independently authored poses.
    scale=min((t-4)/max(f["source_rect"][2] for f in frames),(t-4)/max(f["source_rect"][3] for f in frames))
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp); imgs=[]
        for f in frames:
            i=f["index"]; x,y,bw,bh=f["source_rect"]
            nw,nh=max(1,round(bw*scale)),max(1,round(bh*scale))
            tile=tmp/f"tile{i}.png"; out=tmp/f"{i}.png"
            run(a.master,"-crop",f"{bw}x{bh}+{x}+{y}","+repage","-channel","A","-threshold","75%","+channel","-filter","box","-resize",f"{nw}x{nh}!","-channel","A","-threshold","50%","+channel","-trim","+repage",f"PNG32:{tile}")
            with Image.open(tile) as packed: tw,th=packed.size
            ox=(t-tw)//2; oy=t-1-th
            req(ox>=1 and oy>=1,"packing exceeds gutter")
            run("-size",f"{t}x{t}","xc:none",tile,"-geometry",f"+{ox}+{oy}","-composite","-strip",f"PNG32:{out}")
            with Image.open(out) as packed:
                b=packed.getchannel("A").getbbox()
                req(b and min(b[0],b[1],t-b[2],t-b[3])>=1 and b[3]==t-1,"packed frame gutter/baseline")
                f["packed_bounds"]=list(b)
            imgs.append(out)
        row1=tmp/"row1.png"; row2=tmp/"row2.png"
        run(*imgs[:4],"+append",row1);run(*imgs[4:],"+append",row2)
        run(row1,row2,"-append","-strip",f"PNG32:{a.output}")
    report={"source_size":[w,h],"cell":t,"pivot":[t//2,t-2],"scale":scale,"frames":frames}
    a.report.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(f"Packed {a.output}: 4x2 cells {t}px, one scale {scale:.4f}")
if __name__=="__main__":main()
