#!/usr/bin/env python3
"""Build a new same-origin delivery from an intact V8 source checkout + Godot 4.8 Web export-pack.
Never alter the locked V7 transformer, engine binaries, worklets or save/session contract.
"""
import argparse, gzip, hashlib, json, re, shutil
from pathlib import Path

def info(p):
    b=p.read_bytes()
    return {"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()}

def main():
    ap=argparse.ArgumentParser()
    for arg in ['previous','pack','target','shell','wiki']:
        ap.add_argument(arg,type=Path)
    ap.add_argument('commit');ap.add_argument('tree')
    a=ap.parse_args()
    assert re.fullmatch('[0-9a-f]{40}',a.commit) and re.fullmatch('[0-9a-f]{40}',a.tree)
    prev=a.previous
    prior=json.loads((prev/'DELIVERY_INTEGRITY.json').read_text())
    old=prior['slug']; oldstem='index-'+old
    assert old=='765f77e-gl-b9a43d4'
    for f in (prev/'DELIVERY_INTEGRITY.json',):
        assert f.is_file()
    for name, expected in prior['files'].items():
        assert info(prev/name)==expected, name
    assert info(prev/(oldstem+'.js'))['sha256']=='b9a43d4bb41c8e5a69abd17e3a8e86dc8b99f9b66cfa7a6f9ff5fb8e7a33fafe'
    wasm=gzip.decompress((prev/(oldstem+'.wasm.gz')).read_bytes())
    assert len(wasm)==32012415 and hashlib.sha256(wasm).hexdigest()=='ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0'
    slug=a.commit[:7]+'-gl-b9a43d4'; stem='index-'+slug
    assert not a.target.exists()
    a.target.mkdir(parents=True)
    for ext in ['.js','.audio.worklet.js','.audio.position.worklet.js','.wasm.gz']:
        shutil.copyfile(prev/(oldstem+ext),a.target/(stem+ext))
    shutil.copyfile(prev/'index.png',a.target/'index.png')
    shutil.copyfile(a.pack,a.target/(stem+'.pck'))
    shutil.copyfile(a.wiki,a.target/'wiki.html')
    worker='wbc-wasm-sw-'+slug+'-r2.js'
    (a.target/worker).write_text((prev/('wbc-wasm-sw-'+old+'-r2.js')).read_text().replace(old,slug))
    prior_html=(prev/'index.html').read_text()
    boot=prior_html[prior_html.index('  async function ensureWasmDelivery() {'):prior_html.index('  async function start() {')].replace(old,slug)
    html=a.shell.read_text()
    config={"args":[],"canvasResizePolicy":0,"emscriptenPoolSize":8,"ensureCrossOriginIsolationHeaders":True,"executable":stem,"mainPack":stem+'.pck',"experimentalVK":False,"fileSizes":{stem+'.pck':a.pack.stat().st_size,stem+'.wasm':len(wasm)},"focusCanvas":False,"gdextensionLibs":[],"godotPoolSize":4}
    for before,after in [('$GODOT_PROJECT_NAME','WBC Adventure'),('$GODOT_HEAD_INCLUDE',''),('$GODOT_URL',stem+'.js'),('$GODOT_CONFIG',json.dumps(config,separators=(',',':'))),('  async function start() {',boot+'  async function start() {'),('const engine = new Engine','await ensureWasmDelivery();\n          const engine = new Engine')]:
        assert html.count(before)==1,before
        html=html.replace(before,after)
    (a.target/'index.html').write_text(html)
    (a.target/'SOURCE_SHA.txt').write_text(a.commit+'\n')
    receipt={"source_runtime_sha":a.commit,"source_runtime_tree_sha":a.tree,"engine_source_delivery":old,"patched_bridge_sha256":info(a.target/(stem+'.js'))['sha256'],"decoded_wasm_sha256":hashlib.sha256(wasm).hexdigest(),"pck_sha256":info(a.pack)['sha256'],"slug":slug,"files":{p.name:info(p) for p in sorted(a.target.iterdir())}}
    (a.target/'DELIVERY_INTEGRITY.json').write_text(json.dumps(receipt,indent=2)+'\n')
    assert max(p.stat().st_size for p in a.target.iterdir())<25*1024*1024
    print('PASS: pinned V8 engine + new Godot Web pack',slug)
if __name__=='__main__':main()
