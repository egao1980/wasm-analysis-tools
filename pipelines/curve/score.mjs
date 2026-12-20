import {readFileSync,writeFileSync,copyFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
const id=process.argv[2],root=id+'/', num=Number(id);
const read=n=>readFileSync(n),sha=b=>createHash('sha256').update(b).digest('hex');
const lines=n=>read(n).toString().trim().split('\n');
const tsv=n=>lines(root+n+'.tsv').slice(1).map(l=>l.split('\t'));
const load=n=>new WebAssembly.Instance(new WebAssembly.Module(read(n+'.wasm'))).exports;
const check=n=>lines(n).forEach(l=>{const [hash,file]=l.split('  ');assert.equal(sha(read(file)),hash,file)});
check('start.sha256');
const prev=num===1?'start.sha256':String(num-1).padStart(2,'0')+'/locked.sha256';
check(prev);
const [i,before,functions,forms,known,outerForms,outerSites,outerFunctions,eligible]=lines(root+'stats.txt')[0].split(' ').map(Number);
assert.equal(i,num);
const earlier=new Map();
for(let j=1;j<num;j++){
 const s='s'+String(j).padStart(2,'0');
 for(const r of lines('bank/'+s+'.tsv').slice(1)){
   const [k,t,res,,,provider,wat]=r.split('\t');
   const key=t+'|'+res+'|'+wat;
   if(!provider&&!earlier.has(key))earlier.set(key,s+'.f'+k);
 }
}
assert.equal(before,7222+earlier.size);
const shapes=tsv('shapes'), probes=tsv('probes'),plans=tsv('blind');
const isNew=m=>/^s\d+$/.test(m);
assert.equal(shapes.length,forms);
assert.equal(shapes.filter(r=>r[5]).length,known);
for(const [id,t,res,,,ref,wat] of shapes){
 const match=earlier.get(t+'|'+res+'|'+wat);
 if(match||isNew(ref.split('.')[0]))assert.equal(ref,match);
}
const bank=Object.fromEntries([...new Set(probes.map(r=>r[3]))].map(s=>[s,load('bank/'+s)]));
const P=load(root+'probes'),S=load(root+'shapes');
let seed=2026;
const rand=()=>seed=(Math.imul(seed,1664525)+1013904223)>>>0;
const edge=[0,1,-1,2,-2,3,7,8,15,16,31,32,33,63,64,65,127,128,255,256,1023,1024,65535,65536,0x7fffffff,0x80000000,0xfffffffe];
const tests=Array.from({length:512},(_,n)=>[0,1,2].map(j=>{
 const v=n<edge.length?edge[(n+7*j)%edge.length]:rand()|0;
 return {i32:v,i64:n<edge.length?BigInt(v):(BigInt(v)<<32n)+BigInt(rand()),f32:Math.fround(v/317.7),f64:v/239.9};
}));
for(const [p,k,parent,m,f] of probes){
 const r=shapes[k];assert.equal(m+'.'+f,r[5]);
 const types=r[1].split(',');
 for(const xs of tests){
  const args=types.map((t,i)=>xs[i][t]),v=bank[m][f](...args);
  assert.equal(P[p](...args),v,p);assert.equal(S['f'+k](...args),v,k);
 }
}
const instructions=execFileSync('wasm-objdump',['-d',root+'masked.wasm'],{maxBuffer:1e8}).toString().split('\n').filter(l=>/\|\s+[a-z]/.test(l)&&!l.includes('local[')).length;
function summary(build){
 const a=plans.filter(r=>r[0]===build);
 const keys=shapes.filter(r=>r[5]&&(build==='growing'||!isNew(r[5].split('.')[0])));
 for(const row of a)assert.equal(shapes[row[2]][5],row[3]+'.'+row[4]);
 if(build==='fixed')assert(!a.some(r=>isNew(r[3])));
 return {forms:keys.length,forms3:keys.filter(r=>+r[3]>=3).length,raw:keys.reduce((s,r)=>s+Number(r[4]),0),sites:a.length,helpers:new Set(a.map(r=>r[2])).size,parents:new Set(a.map(r=>r[1])).size,ins:a.reduce((s,r)=>s+Number(r[6]),0)};
}
const rec={id,before,after:before+forms-known,functions,forms,outerForms,outerSites,outerFunctions,eligible,instructions,comparisons:probes.length*512,fixed:summary('fixed'),growing:summary('growing')};
assert(rec.fixed.ins<=rec.growing.ins&&rec.growing.ins<=eligible);
writeFileSync(root+'blind.json',JSON.stringify(rec,null,2)+'\n');
const paths=[prev,...['masked.wasm','stats.txt','shapes.wasm','shapes.tsv','probes.wasm','probes.tsv','blind.tsv','blind.json'].map(n=>root+n)];
writeFileSync(root+'locked.sha256',paths.map(n=>sha(read(n))+'  '+n+'\n').join(''));
for(const ext of ['wasm','tsv'])copyFileSync(root+'shapes.'+ext,'bank/s'+id+'.'+ext);
console.log(id,'fixed',rec.fixed.forms,'growing',known,'of',forms,'coverage',rec.fixed.ins,rec.growing.ins,'of',instructions,'bank',rec.after);
