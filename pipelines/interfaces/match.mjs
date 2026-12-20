import fs from 'node:fs';
import {lift} from './lift.mjs';
import {obs,seq,read,host,emit,wrap,lit,get} from './ports.mjs';
import './requests.mjs';
lift();
const {pos,probes,examples}=JSON.parse(fs.readFileSync('blind/examples.json'));
const frozen=read('induction');
const eqs={};
for(const row of read('programs')){
 const arms=eqs[row.plan]??=seq(+row.period).map(()=>[]);
 arms[+row.residue].push([+row.base,+row.n_slope,+row.width,row.expression,+row.constant,+row.i_stride]);
}
const tests=probes.map((p,i)=>({...p,i}));
const unique=new Map(),answers=[];
for(const ex of examples){
 const key=JSON.stringify(ex.answers);
 if(!unique.has(key)){unique.set(key,answers.length);answers.push(ex.answers)}
 ex.pattern=unique.get(key);delete ex.answers;
}
const indexes=tests.map(({i})=>{
 const table=new Map();
 answers.forEach((a,j)=>{const key=JSON.stringify(a[i]);if(!table.has(key))table.set(key,[]);table.get(key).push(j)});
 return table;
});
const perms=xs=>xs.length?xs.flatMap(x=>perms(xs.filter(y=>x!==y)).map(p=>[x,...p])):[[]];
const all=(keys,acc)=>keys.length?seq(pos.length).flatMap(j=>all(keys.slice(1),{...acc,[keys[0]]:j})):[acc];
function mappings(arm){
 const ops=[...new Set(arm.map(a=>a[3]))];
 const ports=ops.filter(s=>/^r[0-9]+$/.test(s));
 if(ports.length!==pos.length)return [];
 return perms(seq(ports.length)).flatMap(p=>all(ops.filter(s=>s.startsWith('payload')),Object.fromEntries(ports.map((r,j)=>[r,p[j]]))));
}
function actual(e,o,arm,map,t){
 const {n,buffers}=t,m=Buffer.from(e.memory.buffer),base=12288;
 m.fill(193,0,65536);
 buffers.forEach((a,i)=>m.set(a,pos[i]));
 for(const [a,b,w,op,k,d] of arm)for(let i=0;i<(d?n:1);i++){
  const v=op==='literal'?k:op==='n'?n:op==='i'?i:op.startsWith('payload')?buffers[map[op]][i]:
    op.startsWith('l')?pos[map['r'+op.slice(1)]]+n:pos[map[op]];
  if(v===undefined)throw Error('unsupported '+op);
  m.writeUIntLE(v,base+a+b*n+d*i,w);
 }
 const args=o.baseArgs.with(o.base,base).with(o.dimension,n);
 try{return JSON.stringify({ret:e.f(...args),memory:pos.map(p=>m.subarray(p,p+512).toString('base64'))})}
 catch(err){if(!(err instanceof WebAssembly.RuntimeError))throw err;return null}
}
function link(e,o,arms){
 const hits=arms.map((arm,r)=>{
  const trials=tests.filter(t=>t.n%arms.length===r);
  const out=new Map();
  for(const m of mappings(arm)){
   let active;
   for(const t of trials){
    const list=indexes[t.i].get(actual(e,o,arm,m,t))??[];
    active=active?active.filter(j=>list.includes(j)):list;
    if(!active.length)break;
   }
   for(const j of active)out.set(j,[...out.get(j)??[],m]);
  }
  return out;
 });
 return [...hits[0].keys()].filter(j=>hits.every(h=>h.has(j))).map(j=>({pattern:j,bindings:hits.map(h=>h.get(j))}));
}
// Only this deployment target requires the legacy (x,y,n,z) convention.
function lower(o,arms,maps){
 const p=[get(0),get(1),get(3)],n=get(2),ix=get(4),base=lit(12288);
 const out=['i32.const 65536 '+base+' i32.const 2048 memory.copy',base+' i32.const 193 i32.const 2048 memory.fill'];
 arms.forEach((arm,r)=>{
  const m=maps[r];
  if(arms.length>1)out.push(n+' '+lit(arms.length)+' i32.rem_u '+lit(r)+' i32.eq if');
  for(const [a,b,w,op,k,d] of arm){
   if(d)out.push('i32.const 0 local.set 4 block loop '+ix+' '+n+' i32.ge_u br_if 1');
   out.push(lit(12288+a));
   if(b)out.push(n+' '+lit(b)+' i32.mul i32.add');
   if(d)out.push(ix+' '+lit(d)+' i32.mul i32.add');
   out.push(op==='literal'?lit(k):op==='n'?n:op==='i'?ix:op.startsWith('payload')?p[m[op]]+' '+ix+' i32.add i32.load8_u':
    op.startsWith('l')?p[m['r'+op.slice(1)]]+' '+n+' i32.add':p[m[op]]);
   out.push({1:'i32.store8',2:'i32.store16',4:'i32.store'}[w]);
   if(d)out.push(ix+' i32.const 1 i32.add local.set 4 br 0 end end');
  }
  if(arms.length>1)out.push('end');
 });
 out.push(...o.baseArgs.map((v,i)=>i===o.base?base:i===o.dimension?n:lit(v)),'call $f',
  base+' i32.const 65536 i32.const 2048 memory.copy','i32.const 65536 i32.const 0 i32.const 2048 memory.fill',p[1]+' i32.load8_u');
 return wrap({params:seq(4).map(()=>'i32'),results:['i32','i32']},o,'(local i32)',out);
}
const found={},codes=new Map();
for(const group of ['bank','stress'])for(const file of fs.readdirSync(group).filter(f=>f.endsWith('.wasm')).sort()){
 const id=file.slice(0,-5),o=obs[id],arms=eqs[frozen.find(x=>x.opaque===id)?.plan];
 const matches=arms?link(host(group+'/'+id,id),o,arms):[];
 for(const m of matches)if(m.bindings.every(b=>b.length===1)){
   const code=lower(o,arms,m.bindings.map(b=>b[0]));
   if(!codes.has(code)){const name='a'+codes.size;emit(name,code);codes.set(code,name)}
   m.tag=codes.get(code);
 }
 found[id]=matches;
}
fs.writeFileSync('bindings.json',JSON.stringify({examples,found},null,1)+'\n');
const groups=Object.values(found);
console.log({patterns:answers.length,none:groups.filter(m=>!m.length).length,many:groups.filter(m=>m.length>1).length,unique:groups.filter(m=>m.length===1&&m[0].tag).length,tags:codes.size});
