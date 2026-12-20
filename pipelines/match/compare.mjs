import {readFileSync,writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const file = name=>readFileSync(new URL(name,import.meta.url));
const bytes = name=>file(name+'.wasm');
function load(name, imports={}) {
  const m=new WebAssembly.Module(bytes(name));
  for (const x of WebAssembly.Module.imports(m)){
    assert.equal(x.kind,'function');
    (imports[x.module]??={})[x.name]??=()=>{throw Error('Unexpected import '+x.name)};
  }
  return new WebAssembly.Instance(m,imports).exports;
}
// Fixed section boundaries below come from wasm-objdump -h on the included binaries.
function checkReference(name, probe, start, end1, end2) {
  const b=bytes(name), p=bytes(probe);
  assert.deepEqual(b.subarray(0,start),p.subarray(0,start));
  assert.deepEqual(b.subarray(end1),p.subarray(end2));
}
assert.deepEqual(bytes('photon_rs_bg').subarray(0,0x1a5b14),bytes('blind'));
checkReference('squoosh_resize_bg','a-probe',0xe4,0x141,0x199);
checkReference('blind','b-probe',0x127a,0x1f72,0x213a);
const a=load('a'),b=load('b'),refA=load('a-probe'),refB=load('b-probe');
const unary=(f,x,k)=>f.length===1?f(x):f(k,x);
const scan=file('scan.tsv').toString().trim().split('\n').slice(1).map(s=>s.split('\t'));
function candidates(m,ref,lib) {
 return scan.filter(r=>r[0]===lib && r[2]==='1').map(([,id])=>({id:+id,fn:m['probe_'+id],ref:ref['probe_'+id]}));
}
const A=candidates(a,refA,'a'),B=candidates(b,refB,'b');
const buf=new DataView(new ArrayBuffer(4));
function float(i){buf.setUint32(0,i);return buf.getFloat32(0)}
function bits(f){buf.setFloat32(0,f);return buf.getUint32(0)}
let state=197736;
function rand(){return state=(Math.imul(state,1664525)+1013904223)>>>0}
const train=Array.from({length:33},(_,i)=>(i-16)/4);
const test=[-0,0,NaN,Infinity,-Infinity];
for(const v of [0,.5,1,1.5,2,2.5,3,4,Math.PI,2**-126,2**24,3.4028234663852886e38])
 for (let d=-4;d<=4;d++)test.push(float(bits(v)+d),-float(bits(v)+d));
for(let i=0;i<65536;i++)test.push((i-32768+.5)/8192,float(rand()));
function outputs(inputs){
 for(const c of [...A,...B])c.values=inputs.map((x,i)=>{
   const y=unary(c.fn,x,rand()|0),z=unary(c.ref,x,0);
   if (!Object.is(y,z))throw Error('Extraction mismatch for '+c.id+' at '+x);
   return y;
 });
}
outputs(train);
const pairs=A.flatMap(u=>B.map(v=>({u,v})));
const shortlist=pairs.filter(({u,v})=>u.values.every((y,i)=>Object.is(y,v.values[i])));
console.log(A.length,'×',B.length,'=',pairs.length,'pairs;',shortlist.length,'passed',train.length,'screening probes.');
outputs(test);
const passed=[];
for(const {u,v} of shortlist){
 let diffs=0,maxError=0,first;
 for(let i=0;i<test.length;i++)if(!Object.is(u.values[i],v.values[i])){
  diffs++;maxError=Math.max(maxError,Math.abs(u.values[i]-v.values[i]));
  first??=[test[i],u.values[i],v.values[i]];
 }
 if (!diffs)passed.push([u.id,v.id]);
 else console.log('REJECT',u.id,v.id,diffs,maxError,first);
}
console.log('Validation cases per shortlisted pair',test.length,'; extractions checked against reference:',(A.length+B.length)*(train.length+test.length));
for(const u of A)console.log(u.id,'=>',passed.filter(([i])=>i===u.id).map(([,j])=>j).join(',')||'none');
if(process.argv.includes('--write-pairs'))writeFileSync(new URL('pairs.tsv',import.meta.url),passed.map(p=>p.join('\t')+'\n').join(''));
const aa=a.probe_44,bb=b.probe_1958;
for(const x of test){
 const y=float(rand()),v=aa(x,y);
 for (const f of [bb,refA.probe_44,refB.probe_1958])assert.equal(v,f(x,y));
}
console.log('Maximum helper also agreed on',test.length,'two-input cases.');
if(process.argv.includes('--discover-only'))process.exit(0);
// One shared instance per run. Counters observe each redirected call.
const shared=load('shared'),count={};
const hooked=Object.fromEntries(Object.entries(shared).map(([k,f])=>[k,(...args)=>{count[k]=(count[k]||0)+1;return f(...args)}]));
const linkedA=load('a-linked',{shared:hooked}),linkedB=load('b-linked',{shared:hooked});
for(const [original,linked] of [[refA,linkedA],[refB,linkedB]]) {
 assert.deepEqual(Object.keys(original).sort(),Object.keys(linked).sort());
 for(const [name,fn] of Object.entries(original))if(typeof fn==='function')assert.equal(fn.length,linked[name].length);
}
let checks=0;
for(const [u,v] of [[23,1480],[54,1969]]){
 const aliases=passed.filter(([i])=>i===u).map(([,j])=>j);
 assert.ok(aliases.includes(v));
 for (const x of test){
  const result=refA['probe_'+u](0,x);
  assert.equal(linkedA['probe_'+u](149,x),result);checks++;
  for(const j of aliases){
   assert.equal(unary(linkedB['probe_'+j],x,23),result);checks++;
  }
 }
}
for (const x of test) {
 const y=float(rand());
 assert.equal(linkedA.probe_44(x,y),refA.probe_44(x,y));
 assert.equal(linkedB.probe_1958(x,y),refB.probe_1958(x,y));
 checks+=2;
}
assert.deepEqual(count,{catmull_rom:5*test.length,triangle:5*test.length,max_prefer_first:2*test.length});
console.log('Relinked comparisons',checks,'actual shared calls',count);
function touched(name,id) {
 const instance=load(name), mem=new Uint8Array(instance.memory.buffer),before=mem.slice();
 const y=instance['probe_'+id](0.25);
 const changes=[];
 for(let i=0;i<mem.length;i++)if(before[i]!==mem[i])changes.push([i,before[i],mem[i]]);
 return {y,changes};
}
const r=touched('a-probe',46),p=touched('b-probe',1465);
assert.equal(r.y,p.y);assert.equal(r.changes.length,0);assert.ok(p.changes.length>0);
console.log('Same value, different memory writes on 0.25:',r,p);
