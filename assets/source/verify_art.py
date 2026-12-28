#!/usr/bin/env python3
"""Verify the checked-in WBC artwork (Pillow). This never transforms source art."""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / 'assets/source'
ORDER = ['neutrophil','monocyte','lymphocyte','eosinophil','basophil','spike','rod','prism','boss']
NATIVE = [32,48,32,32,32,32,48,32,64]
def digest(x): return hashlib.sha256(x).hexdigest()
def json_read(p): return json.loads(p.read_text(encoding='utf-8'))
def ensure(condition, detail):
    if not condition: raise ValueError(detail)
def verify():
    lock=json_read(DIR/'SOURCE_LOCK.json')
    prompts=json_read(DIR/'PROMPTS.json')['prompts']
    actor=json_read(ROOT/'assets/sprites/manifest.json')['sprites']
    vfx=json_read(ROOT/'assets/vfx/manifest.json')
    ensure((DIR/'.gdignore').is_file(), 'raw sources must not be imported by Godot')
    ensure(set(actor)==set(ORDER), 'nine exact actor IDs required')
    ensure(len(lock['originals'])==10 and set(lock['originals'])==set(prompts), 'ten source/prompt entries')
    for k,v in {**{'master_'+k:v for k,v in lock['originals'].items()},**lock['runtime']}.items():
        p=ROOT/v['path']; raw=p.read_bytes()
        ensure(len(raw)==v['bytes'] and digest(raw)==v['sha256'], k+': byte/hash mismatch')
        with Image.open(p) as im:
            ensure(im.format=='PNG' and list(im.size)==v['size'],k+': not expected PNG/dimensions'); im.verify()
    def check_grid(ident,texture,entries,t,rows,pivot,srcsz):
        ensure(texture.size==(4*t,rows*t),ident+': grid mismatch')
        alpha=texture.getchannel('A'); levels={i for i,n in enumerate(alpha.histogram()) if n}
        ensure(levels=={0,255},ident+': alpha must be binary')
        seen=set(); bounds=[]; hashes=[]; coverage=[]; adjacent_diff=[]
        prev=None
        for idx,e in enumerate(entries):
            r,c=divmod(idx,4); img=texture.crop((c*t,r*t,(c+1)*t,(r+1)*t)); px=img.tobytes()
            hashes.append(digest(px));seen.add(hashes[-1])
            box=img.getchannel('A').getbbox();ensure(box is not None,ident+': empty frame')
            x0,y0,x1,y1=box
            ensure(min(x0,y0,t-x1,t-y1)>=1,ident+': clipped edge')
            ensure([x0,y0,x1-1,y1-1]==e['packed_bounds'],ident+': manifest packed bounds mismatch '+str(idx))
            u,v,w,h=e['source_rect']; ensure(0<=u and 0<=v and w>0 and h>0 and u+w<=srcsz[0] and v+h<=srcsz[1],ident+': invalid source frame')
            bounds.append([x0,y0,x1-x0,y1-y0]);coverage.append(img.getchannel('A').histogram()[255])
            if prev is not None and c!=0: adjacent_diff.append(sum(px[i:i+4]!=prev[i:i+4] for i in range(0,len(px),4)))
            prev=px
        ensure(len(seen)==4*rows,ident+': cloned frame bytes')
        ensure(min(adjacent_diff)>0,ident+': static cycle')
        return dict(cell=t,tracks=rows,pivot=pivot,unique_frames=len(seen),opaque_px=coverage,
                    bounding_boxes_xywh=bounds,adjacent_changed_pixel_counts=adjacent_diff,rgba_sha256=hashes)
    report=dict(scope='Asset file/packing QA only. Not runtime, performance or owner acceptance.',actors={},vfx=None)
    for name,t in zip(ORDER,NATIVE):
        m=actor[name]; ensure(m['frame_width']==m['frame_height']==t and m['pivot']==[t//2,t-2],name+': cell/pivot')
        with Image.open(ROOT/m['source']) as master: srcsz=master.size
        ensure(list(srcsz)==m['source_size'],name+': wrong master dimensions')
        ensure(m['source']==lock['originals'][m['prompt_key']]['path'],name+': wrong original')
        ensure(name in lock['originals'][m['prompt_key']]['produces'],name+': not in source index')
        with Image.open(ROOT/lock['runtime'][name]['path']) as im:
            report['actors'][name]=check_grid(name,im.convert('RGBA'),m['frames'],t,2,m['pivot'],srcsz)
    ensure(vfx['pivot']==[12,12] and vfx['tracks']==['ally_projectile','enemy_projectile','ward_impact'],'VFX track mapping')
    with Image.open(ROOT/vfx['source']) as master: vs=master.size
    with Image.open(ROOT/lock['runtime']['shared_vfx']['path']) as im:
        report['vfx']=check_grid('shared_vfx',im.convert('RGBA'),vfx['frames'],24,3,vfx['pivot'],vs)
    with Image.open(ROOT/'assets/arena.png') as im:
        ensure(im.size==(360,440) and im.convert('RGBA').getchannel('A').getextrema()==(255,255),'arena size/opacity')
    report.update(original_masters=10,runtime_png_bytes=sum(i['bytes'] for i in lock['runtime'].values()),
                  actor_frames=sum(i['unique_frames'] for i in report['actors'].values()),effect_frames=report['vfx']['unique_frames'],arena=[360,440],verdict='PASS')
    return report
def plate(out):
    # True native cells centered inside uniform slots. Only presentation text/background added.
    w,h=754,687; im=Image.new('RGB',(w,h),'#171b29'); draw=ImageDraw.Draw(im)
    def font(size):
        for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf','/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf'):
            if Path(f).is_file(): return ImageFont.truetype(f,size)
        return ImageFont.load_default()
    f=font(13); sm=font(11); title=font(22)
    draw.text((17,12),'WBC ADV / ANIMATION REGISTER',font=title,fill='#eff9f4')
    draw.text((18,44),'Original game pixels at 1:1. Eight separately authored poses per actor; columns are not scaled.',font=sm,fill='#a5b9c5')
    draw.text((16,70),'CLASS / CELL',font=sm,fill='#70e7c5'); ox=148; step=72
    draw.text((ox+4,70),'01 - 04  MOVE / IDLE',font=sm,fill='#70e7c5')
    draw.text((ox+4*step+4,70),'05 - 08  ACTION',font=sm,fill='#ffb56a')
    for n,(name,t) in enumerate(zip(ORDER,NATIVE)):
        y=88+n*59; draw.rectangle((7,y,w-8,y+56),fill=('#292332' if n%2==0 else '#302635'))
        draw.text((17,y+11),name.capitalize(),font=f,fill='#eff9f4')
        draw.text((18,y+32),f'{t} x {t} px',font=sm,fill='#bfa9b8')
        tex=Image.open(ROOT/f'assets/sprites/{name}.png').convert('RGBA')
        for i in range(8):
            rr,cc=divmod(i,4); tile=tex.crop((cc*t,rr*t,(cc+1)*t,(rr+1)*t))
            xy=(ox+i*step+(step-t)//2,y+52-t)
            im.paste(tile,xy,tile)
    y=634; draw.text((18,y),'Shared VFX / 24 px',font=f,fill='#eff9f4')
    tex=Image.open(ROOT/'assets/vfx/shared.png').convert('RGBA')
    for i in range(12):
        r,c=divmod(i,4);tile=tex.crop((c*24,r*24,c*24+24,r*24+24))
        im.paste(tile,(ox+i*46,y-2),tile)
    draw.text((18,666),'HUD roster portraits reuse the move-01 frame. This sheet is a source-art register, not a gameplay screenshot.',font=sm,fill='#bfa9b8')
    im.save(out)
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--report',type=Path);p.add_argument('--contact',type=Path)
    a=p.parse_args();r=verify()
    if a.report:a.report.write_text(json.dumps(r,indent=2)+'\n')
    if a.contact:plate(a.contact)
    print(f"{r['verdict']} | {r['original_masters']} locked originals | {r['actor_frames']} actor + {r['effect_frames']} VFX frames | 360x440 arena | {r['runtime_png_bytes']} runtime PNG bytes")
