import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
const read=n=>readFileSync(new URL(n,import.meta.url));
const lines=n=>read(n).toString().trim().split('\n');
for(const file of ['freeze.sha256','before.sha256','after.sha256','blind.sha256'])for(const line of lines(file)){
 const [hash,path]=line.split('  ');assert.equal(createHash('sha256').update(read(path.replace(/^heldout\//,''))).digest('hex'),hash,path);
}
const rows=n=>lines(n+'.tsv').slice(1).map(l=>l.split('\t'));
const load=n=>new WebAssembly.Instance(new WebAssembly.Module(read(n+'.wasm'))).exports;
const shapes=rows('shapes'),probes=rows('probes'),plans=rows('blind'),p=load('probes'),e=load('shapes');
const mem=Object.fromEntries([...new Set(probes.map(r=>r[3]))].map(s=>[s,load('bank/'+s)]));
let seed=2408;
const rand=()=>seed=(Math.imul(seed,1664525)+1013904223)>>>0;
const edge=[0,1,2,-1,-2,3,4,5,7,8,9,15,16,17,31,32,33,63,64,65,127,128,129,255,256,257,65535,65536,131071,131072,131073,131074,0x7fffffff,0x80000000,0xfffffffc,0xf0f0f0f0];
const inputs=Array.from({length:4096},(_,i)=>i<edge.length**2?[edge[i%edge.length],edge[Math.floor(i/edge.length)],edge[(i*5+7)%edge.length]]:i<2048?[i,i-4,i+131072]:[rand(),rand(),rand()]);
for(const [pid,id,parent,src,name] of probes){
 const [,types,,, ,ref]=shapes[id];assert.equal(ref,src+'.'+name);
 for(const a of inputs){
   const args=types.split(',').map((t,i)=>t==='i64'?BigInt(a[i]):a[i]);
   const value=mem[src][name](...args);
   assert.equal(p[pid](...args),value,pid);
   assert.equal(e['f'+id](...args),value,id);
 }
}
const count=(r,i)=>new Set(r.map(a=>a[i])).size;
for(const n of ['base','plus','base3','plus3']){
 const min=n.endsWith('3')?3:2;
 const raw=probes.filter(r=>(n.startsWith('plus')||r[3]!=='brotli')&&+shapes[r[1]][3]>=min);
 const a=plans.filter(r=>r[0]===n), added=a.filter(r=>r[3]==='brotli');
 for(const r of a)assert(raw.some(p=>p[1]===r[2]&&p[2]===r[1]&&p[3]===r[3]&&p[4]===r[4]));
 console.log(n,JSON.stringify({forms:count(raw,1),raw:raw.length,helpers:count(a,2),sites:a.length,parents:count(a,1),instructions:a.reduce((s,r)=>s+Number(r[6]),0),added:added.length,addedHelpers:count(added,2)}));
}
console.log(probes.length*4096,'occurrence comparisons, including',probes.filter(r=>r[3]==='brotli').length*4096,'Brotli comparisons');
