#!/usr/bin/env python3
"""Stage 02 art normalization and QA; original ImageGen masters are never modified.
Run --pack only when deliberately (re)packing originals; no art-generation fallback.
Dependencies: Pillow, numpy, scipy for packing. Verification only requires Pillow.
"""
from __future__ import annotations
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[3]
SRC=ROOT/'assets/source/stage02'
DST=ROOT/'assets/stages/stage02'

def digest(b): return hashlib.sha256(b).hexdigest()
def read(p): return json.loads(p.read_text(encoding='utf-8'))
def write(p,x): p.write_text(json.dumps(x,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def require(q,msg):
    if not q: raise ValueError(msg)
def desc(p):
    with Image.open(p) as image:
        return {'path':str(p.relative_to(ROOT)), 'sha256':digest(p.read_bytes()),'bytes':p.stat().st_size,'size':list(image.size),'png_mode':image.mode}
def pack_arena():
    with Image.open(SRC/'arena_master.png') as original:
        require(original.format=='PNG','arena master must be PNG')
        w,h=original.size
        require(abs(w/h-360/440)<.06,'arena master aspect mismatch')
        # Build one indexed palette from the artist's own RGB after area-resize.
        # Weight the small core region so the very bright goal is not averaged
        # away by the predominantly dark floor. Preserve rare gold gem colors.
        import numpy as np
        image=original.convert('RGB').resize((360,440),Image.Resampling.BOX)
        pix=np.asarray(image);core=pix[356:440,135:225];flat=core.reshape(-1,3)
        rv,gv,bv=flat[:,0].astype(int),flat[:,1].astype(int),flat[:,2].astype(int)
        glints=flat[(rv>140)&(rv>bv+45)&(gv>100)]
        train=np.concatenate([pix.reshape(-1,3),np.tile(flat,(7,1)),np.tile(glints,(24,1))],axis=0)
        palette=Image.fromarray(train.reshape((1,-1,3))).quantize(colors=160,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
        image.quantize(palette=palette,dither=Image.Dither.NONE).save(DST/'arena.png',optimize=True)
def pack_boss():
    import numpy as np
    from scipy.ndimage import label
    t=64
    src=Image.open(SRC/'boss_master.png').convert('RGBA')
    w,h=src.size; require(abs(w/h-2.0)<.1,'source sheet must be 4x2 square cells')
    raw=np.asarray(src)
    cells=[]
    for idx in range(8):
        r,c=divmod(idx,4); x0,x1=round(c*w/4),round((c+1)*w/4); y0,y1=round(r*h/2),round((r+1)*h/2)
        tile=raw[y0:y1,x0:x1,:]
        a=tile[:,:,3]
        labels,n=label(a>=192,structure=np.ones((3,3),int))
        areas=np.bincount(labels.ravel());areas[0]=0
        require(n>0 and areas.max()>50,'empty actor source frame')
        main=int(np.argmax(areas)); ys,xs=np.where(labels==main)
        ly,lx,ry,rx=ys.min(),xs.min(),ys.max()+1,xs.max()+1
        # Preserve appendages in substantial nearby alpha components, discard detached noise.
        keep=(labels==main)
        for k in range(1,n+1):
            if k==main or areas[k]<.009*areas[main]:continue
            y,x=np.where(labels==k); gapx=max(0,lx-int(x.max()),int(x.min())-rx)
            gapy=max(0,ly-int(y.max()),int(y.min())-ry)
            if gapx<(x1-x0)*.12 and gapy<(y1-y0)*.14:keep|=(labels==k)
        yy,xx=np.where(keep)
        l,rgt,top,bot=int(xx.min()),int(xx.max()+1),int(yy.min()),int(yy.max()+1)
        # Fixed contact anchor combines lower-body mass median and bbox midpoint.
        lower=xx[yy>=round(top+.72*(bot-top))]
        mid=(l+rgt-1)/2; px=.5*float(np.median(lower))+.5*mid if len(lower) else mid
        cells.append(dict(tile=tile,mask=keep,pivot_x=px,bounds=(l,top,rgt,bot),source_rect=[x0+l,y0+top,rgt-l,bot-top],source_contact=[round(x0+px),y0+bot-1]))
    scale=min((t/2-1.75)/max(max(z['pivot_x']-z['bounds'][0],z['bounds'][2]-z['pivot_x']) for z in cells),(t-4.4)/max(z['bounds'][3]-z['bounds'][1] for z in cells))
    atlas=np.zeros((2*t,4*t,4),dtype=np.uint8)
    frame_rows=[]
    for idx,z in enumerate(cells):
        r,c=divmod(idx,4);tile=z['tile'];mask=z['mask']; px=z['pivot_x']; l,top,rt,bt=z['bounds']
        lift=1 if idx in (1,3) else 0; anchor_y=t-2-lift
        frame=np.zeros((t,t,4),dtype=np.uint8)
        # Same magnification for all poses; 9-area samples and coverage produce hard true-alpha pixels.
        for y in range(t):
            for x in range(t):
                sx=px+(x+.5-t/2)/scale;sy=bt-.5+(y+.5-anchor_y)/scale
                sample=[]
                for v in (-1,0,1):
                    for u in (-1,0,1):
                        xx=round(sx+u/(3*scale));yy=round(sy+v/(3*scale))
                        if 0<=yy<tile.shape[0] and 0<=xx<tile.shape[1] and mask[yy,xx]:
                            sample.append(tile[yy,xx,:3])
                if len(sample)>=4:
                    frame[y,x,:3]=np.round(np.mean(sample,axis=0)).astype(np.uint8)
                    frame[y,x,3]=255
        atlas[r*t:(r+1)*t,c*t:(c+1)*t]=frame
        ys,xs=np.where(frame[:,:,3]>0)
        require(len(xs)>0,'empty packed frame')
        frame_rows.append({'index':idx,'track':'move' if idx<4 else 'action','source_rect':z['source_rect'],'source_contact':z['source_contact'],'packed_bounds':[int(xs.min()),int(ys.min()),int(xs.max()),int(ys.max())]})
    # Shared opaque RGB palette for all 8 poses, with a dedicated transparent index.
    rgb=atlas[:,:,:3]
    opaque=atlas[:,:,3]>0
    palette_image=Image.fromarray(rgb[opaque].reshape((1,-1,3)))  # avoid sampling transparent RGB
    palette_image=palette_image.quantize(colors=31,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
    cmap=palette_image.getpalette()[:31*3]
    mapped=np.array(palette_image,dtype=np.uint8).reshape(-1)+1
    indices=np.zeros(atlas.shape[:2],dtype=np.uint8);indices[opaque]=mapped
    out=Image.fromarray(indices,'P')
    out.putpalette(([0,0,0]+list(cmap)+[0]*768)[:768]);out.info['transparency']=0
    out.save(DST/'boss.png',transparency=0,optimize=True)
    return frame_rows,list(src.size)

def lock():
    require((ROOT/'assets/source/.gdignore').is_file(),'originals must remain excluded from Godot')
    frame_rows,source_size=pack_boss()
    pack_arena()
    manifest={'schema_version':1,'stage_id':'stage02','name':'Ngã ba mạch','arena':{'path':'res://assets/stages/stage02/arena.png','width':360,'height':440,'visual_ingress':[[85,30],[180,30],[275,30]],'core_visual':[180,400],'geometry':'Visual only; no collision or simulation authority.','source':'assets/source/stage02/arena_master.png'},'boss':{'id':'boss','name':'Nang Chúa','role':'boss','path':'res://assets/stages/stage02/boss.png','frame_width':64,'frame_height':64,'cols':4,'rows':2,'pivot':[32,62],'track_move':0,'track_action':1,'facing':'+X','filter':'nearest','transparent_gutter':True,'source':'assets/source/stage02/boss_master.png','source_size':source_size,'frames':frame_rows},'effects':'Existing assets/vfx/shared.png is reused; phase warnings remain renderer-driven.'}
    write(DST/'manifest.json',manifest)
    source_files=['arena_master.png','boss_master.png']
    write(SRC/'SOURCE_LOCK.json',{'schema':1,'stage_id':'stage02','method':'OpenAI built-in ImageGen, original WBC artwork; unmodified raw PNG bytes archived. No external image references.','prompts':'assets/source/stage02/PROMPTS.json','originals':{p:desc(SRC/p) for p in source_files},'runtime':{p:desc(DST/p) for p in ['arena.png','boss.png']}})

def verify():
    d=read(DST/'manifest.json');lock_data=read(SRC/'SOURCE_LOCK.json')
    require(d['stage_id']==lock_data['stage_id']=='stage02','Stage ID wrong')
    require((ROOT/'assets/source/.gdignore').is_file(),'source import disabled')
    prompts=read(SRC/'PROMPTS.json');require(set(prompts['prompts'])=={'arena','boss'},'prompt keys')
    require(len(lock_data['originals'])==2 and len(lock_data['runtime'])==2,'asset lock inventory')
    for x in (*lock_data['originals'].values(),*lock_data['runtime'].values()):
        p=ROOT/x['path'];raw=p.read_bytes()
        require(len(raw)==x['bytes'] and digest(raw)==x['sha256'],'asset SHA/byte mismatch '+str(p))
        with Image.open(p) as im:
            require(im.format=='PNG' and list(im.size)==x['size'],'not expected PNG dimensions'); im.verify()
    a=d['arena'];b=d['boss']
    require([a['width'],a['height']]==[360,440] and a['visual_ingress']==[[85,30],[180,30],[275,30]] and a['core_visual']==[180,400],'arena intent mismatch')
    with Image.open(DST/'arena.png') as im:
        require(im.size==(360,440) and im.convert('RGBA').getchannel('A').getextrema()==(255,255),'arena size/opacity')
    with Image.open(SRC/'boss_master.png') as src:
        master_alpha=src.convert('RGBA').getchannel('A')
        raw_range=master_alpha.getextrema();hist=master_alpha.histogram()
        require(list(src.size)==b['source_size'] and src.mode=='RGBA' and raw_range[0]<=8 and raw_range[1]>=240,'invalid foreground/background master alpha')
        require(sum(hist[:20])>=.15*src.width*src.height and sum(hist[192:])>=.1*src.width*src.height,'master lacks transparent margins or substantial actor')
        W,H=src.size
    require([b['frame_width'],b['frame_height'],b['cols'],b['rows']]==[64,64,4,2] and b['pivot']==[32,62],'boss atlas contract')
    tex=Image.open(DST/'boss.png').convert('RGBA')
    require(tex.size==(256,128),'atlas grid mismatch')
    levels={i for i,n in enumerate(tex.getchannel('A').histogram()) if n}
    require(levels=={0,255},'packed alpha must be binary')
    hashes=[];bounds=[];opaque=[];src_rects=[];prev=None;changed=[]
    require(len(b['frames'])==8,'frame count')
    for i,m in enumerate(b['frames']):
        r,c=divmod(i,4);require(m['index']==i and m['track']==('move' if r==0 else 'action'),'frame ordering')
        x,y,w,h=m['source_rect'];require(0<=x and 0<=y and w>0 and h>0 and x+w<=W and y+h<=H,'source bounds')
        src_rects.append(m['source_rect'])
        f=tex.crop((c*64,r*64,(c+1)*64,(r+1)*64));box=f.getchannel('A').getbbox()
        require(box is not None,'empty frame')
        x0,y0,x1,y1=box
        require(min(x0,y0,64-x1,64-y1)>=1,'no alpha gutter')
        require([x0,y0,x1-1,y1-1]==m['packed_bounds'],'manifest packed bounds')
        raw=f.tobytes();hashes.append(digest(raw));bounds.append([x0,y0,x1-x0,y1-y0]);opaque.append(f.getchannel('A').histogram()[255])
        if prev is not None and c:changed.append(sum(raw[ix:ix+4]!=prev[ix:ix+4] for ix in range(0,len(raw),4)))
        prev=raw
    require(len(set(hashes))==8 and len({tuple(x) for x in src_rects})==8 and min(changed)>0,'frame duplication')
    return {'scope':'File/packing QA only, not actual gameplay, owner or hardware approval.','verdict':'PASS','stage_id':'stage02','unique_actor_frames':len(set(hashes)),'alpha_levels':sorted(levels),'raw_master_alpha_range':list(raw_range),'raw_master_alpha_threshold':192,'cell':64,'contact_pivot':[32,62],'atlas':[256,128],'arena':[360,440],'source_masters':2,'runtime_total_png_bytes':sum(x['bytes'] for x in lock_data['runtime'].values()),'source_rects_xywh':src_rects,'packed_bounds_xywh':bounds,'opaque_px':opaque,'adjacent_changed_pixel_counts':changed,'rgba_sha256':hashes}

def register():
    w,h=754,250
    im=Image.new('RGB',(w,h),'#161828');draw=ImageDraw.Draw(im)
    def font(n):
        for p in ('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf','/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf'):
            if Path(p).is_file():return ImageFont.truetype(p,n)
        return ImageFont.load_default()
    title=font(20);small=font(12);text=font(14)
    draw.text((12,8),'WBC ADV / STAGE 02 / NANG CHÚA',font=title,fill='#eff5ff')
    draw.text((12,38),'True 1:1 game pixels. 4 source-authored idle/motion + 4 source-authored action keys.',font=small,fill='#afc2dc')
    draw.rectangle((10,62,w-10,178),fill='#24213f')
    draw.text((18,78),'64×64 cell',font=text,fill='#e9e8fa')
    draw.text((18,105),'Contact 32,62',font=small,fill='#9facc6')
    draw.text((155,68),'01 - 04 MOVE / IDLE',font=small,fill='#82ebd6')
    draw.text((444,68),'05 - 08 ACTION',font=small,fill='#ebbbff')
    tex=Image.open(DST/'boss.png').convert('RGBA')
    for i in range(8):
        r,c=divmod(i,4); f=tex.crop((c*64,r*64,(c+1)*64,(r+1)*64));xy=(150+i*72,105);im.paste(f,xy,f)
    draw.text((12,196),'Cocoon / three-spore crown / pale ice-white shoulders',font=text,fill='#c6c3ff')
    draw.text((12,222),'Asset register only. Real 360×640 gameplay review is recorded separately.',font=small,fill='#9facc6')
    im.save(SRC/'ANIMATION_REGISTER.png')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--pack',action='store_true');p.add_argument('--report',action='store_true');args=p.parse_args()
    if args.pack:lock()
    r=verify()
    if args.report:write(SRC/'QA.json',r);register()
    print(f"PASS | stage02 | {r['source_masters']} source masters | {r['unique_actor_frames']} distinct authored poses | 360x440 arena | {r['runtime_total_png_bytes']} runtime PNG bytes")
