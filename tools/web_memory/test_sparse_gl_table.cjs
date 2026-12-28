const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const {test} = require("node:test");
const code = fs.readFileSync(path.join(__dirname,"sparse_gl_table.js"),"utf8");
const ctx = vm.createContext({});
vm.runInContext(code + "\nthis.Table = WbcSparseGLTable;", ctx);
const Table = ctx.Table;

function reserveLegacy(a, stop) {
    for (let i = a.length; i < stop; i++) a[i] = null;
}
function compare(legacy, sparse, keys) {
    assert.equal(sparse.length, legacy.length);
    for (const key of keys) assert.equal(sparse.get(key), legacy[key], "key=" + key);
}

test("zero, allocated, deleted, historical translated null and future undefined", () => {
    const a = [], b = new Table(), x = {name:1}, y = {name:19};
    compare(a,b,[0,1,19,-1]);
    reserveLegacy(a,1);b.reserve(1);
    a[1]=x;b.set(1,x);
    compare(a,b,[0,1,2,19]);
    a[1]=null;b.remove(1);
    reserveLegacy(a,19);b.reserve(19);
    a[19]=y;b.set(19,y);
    compare(a,b,[0,1,2,18,19,20,99]);
    assert.equal(b.entries.size,1);
    assert.equal(b.ranges.length,1);
});

test("invalid future deletion, actual holes, out-of-order writes, extra property semantics", () => {
    const a=[], b=new Table(), o={name:11};
    reserveLegacy(a,3);b.reserve(3);
    a[3]=o;b.set(3,o);
    a[100]=null;b.remove(100);
    compare(a,b,Array.from({length:110},(_,i)=>i));
    reserveLegacy(a,20);b.reserve(20);
    a[20]=o;b.set(20,o);
    a[20]=null;b.remove(20);
    a[50]=undefined;b.set(50,undefined);
    a[-1]=null;b.remove(-1);
    a["01"]=o;b.set("01",o);
    reserveLegacy(a,105);b.reserve(105);
    compare(a,b,[...Array.from({length:110},(_,i)=>i),-1,"-1","01","0","20"]);
    assert.equal(b.get(4),undefined);
    assert.equal(b.get(20),null);
    assert.equal(b.get(50),undefined);
});

test("deterministic differential operations on all shared-counter tables", () => {
    const legacy=Array.from({length:12},()=>[]);
    const sparse=Array.from({length:12},()=>new Table());
    let rng=0x153412, counter=1;
    function random(max) {rng=(Math.imul(rng,1664525)+1013904223)>>>0;return rng%max;}
    for (let i=0;i<5000;i++) {
        const n=random(12), a=legacy[n],b=sparse[n];
        const op=random(5);
        if(op<=1) {
            const id=counter++,value={name:id};
            reserveLegacy(a,id);b.reserve(id);
            a[id]=value;b.set(id,value);
        } else if(op===2) {
            const id=random(counter+100);
            a[id]=null;b.remove(id);
        } else if(op===3) {
            const id=random(counter+100);
            a[id]=undefined;b.set(id,undefined);
        } else {
            const id=random(counter+200);assert.equal(b.get(id),a[id]);
        }
        compare(a,b,[0,random(counter+100),random(counter+200),-1]);
    }
    for(let n=0;n<12;n++) compare(legacy[n],sparse[n],Array.from({length:legacy[n].length+2},(_,i)=>i));
});

test("120k monotonic shared IDs remain bounded by live entries and one interval/table", () => {
    const tables=Array.from({length:12},()=>new Table());
    const last=Array(12).fill(null);
    let counter=1;
    for(let i=0;i<120000;i++){
        const n=i%12,t=tables[n],id=counter++;
        t.reserve(id);t.set(id,{name:id});
        if(last[n]!==null) {
            t.remove(last[n]);
            assert.equal(t.get(last[n]),null);
        }
        last[n]=id;
    }
    assert.equal(counter,120001);
    for(let n=0;n<12;n++){
      const t=tables[n];
      assert.equal(t.entries.size,1);
      assert.equal(t.ranges.length,1);
      assert.equal(t.extra.size,0);
      assert.equal(t.get(last[n]).name,last[n]);
      assert.equal(t.length,last[n]+1);
      assert.equal(t.get(last[n]+1),undefined);
    }
});
