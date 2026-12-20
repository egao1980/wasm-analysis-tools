// No key, reference caller, target source, fit labels or output formula here.
import fs from 'node:fs';
import {harness,ids} from './harness.mjs';
const root=12288, scratch=4096, gap=1024, origin=4096;
const frame=Buffer.alloc(11264,193);
for(let i=0;i<frame.length;i++)frame[i]=(i*67+(i>>>6)*41+19)&255;
const ptr=i=>origin+gap*i;
const sum=xs=>xs.reduce((a,b)=>a+b,0);
function limits(valid,inside,ceiling){
 let lo=-1,hi=inside;
 while(hi-lo>1){const mid=(hi+lo)>>>1;if(valid(mid))hi=mid;else lo=mid}
 const start=hi;lo=inside;hi=ceiling+1;
 while(hi-lo>1){const mid=(hi+lo)>>>1;if(valid(mid))lo=mid;else hi=mid}
 return [start,lo];
}
function signature(api){
 const found=[];
 for(let j=0;j<2;j++){
  const seen=(p,n)=>api.invoke(j?[n,p]:[p,n]).accesses.filter(([a,w])=>a>=p&&a<p+scratch&&w>0);
  const a=seen(root,3),b=seen(root+257,3);
  if(a.length&&b.length&&b[0][0]-a[0][0]===257)found.push(j);
 }
 if(found.length!==1)throw Error('argument ambiguity');
 const arg=found[0],args=(p,n)=>arg?[n,p]:[p,n];
 const ungated=n=>api.invoke(args(root,n)).accesses.some(([a,w])=>a>=root&&a<root+scratch&&w>0);
 let cap=4;while(cap<4096&&ungated(cap))cap*=2;
 const [lo,hi]=limits(ungated,3,cap);
 return {arg,args,lo,hi};
}
function cellsOf(run){
 const seen=new Map();
 for(const [a,w] of run.accesses)if(a>=root&&a<root+scratch&&w>0)seen.set(a-root,w);
 return seen;
}
function seed(call,n){
 const wire=Buffer.alloc(scratch,193),known=new Set();
 for(let t=0;t<160;t++){
  const run=call(wire),cells=cellsOf(run);
  let fresh=false;
  for(const [at,w] of cells)if(!known.has(at)){
   if(w>4)throw Error('wide scalar');
   known.add(at);wire.writeUIntLE(w===4?origin:0,at,w);fresh=true;
  }
  if(fresh)continue;
  if(run.ok)return {wire,cells};
  let advance=false;
  search:for(const [at,w] of [...cells].reverse()){
   const old=wire.readUIntLE(at,w);
   for(const v of [n,0,1,origin+n,origin,ptr(1),ptr(2)]){
    if(v===old||v>=2**(8*w))continue;
    wire.writeUIntLE(v,at,w);
    const next=call(wire);
    if(next.ok||[...cellsOf(next).keys()].some(k=>!known.has(k))){advance=true;break search}
   }
   wire.writeUIntLE(old,at,w);
  }
  if(!advance)break;
 }
 throw Error('no seed');
}
function observe(api,sig,n){
 const call=(w,init=frame)=>api.invoke(sig.args(root,n),w,root,init);
 const {wire,cells}=seed(call,n);
 const read=a=>wire.readUIntLE(a,cells.get(a));
 const put=(a,v)=>wire.writeUIntLE(v,a,cells.get(a));
 const test=(a,v)=>{const old=read(a);put(a,v);const r=call(wire);put(a,old);return r};
 const ops=[],field=(a,op,j='')=>ops.push([a,cells.get(a),op,j]);
 const idx=[...cells.keys()].filter(a=>read(a)===0&&test(a,n-1).ok&&!test(a,n).ok).sort((a,b)=>a-b);
 idx.forEach((a,i)=>{put(a,i);field(a,'i',i)});
 const linked=[],free=[],addresses=[];
 for(const [a,w] of cellsOf(call(wire))){
  cells.set(a,w);
  if(idx.includes(a))continue;
  if(test(a,0).ok&&test(a,1).ok){put(a,0);free.push(a)}
  else if(read(a)===origin)addresses.push(a);
  else if(read(a)===origin+n)linked.push(a);
  else if(read(a)===n)field(a,'n');
  else field(a,'literal',read(a));
 }
 if(!addresses.length)throw Error('no addresses');
 const regions=addresses.map((a,i)=>({slot:a,p:ptr(i),linked:[],reads:new Set(),writes:new Set(),early:new Set()}));
 for(const r of regions){
  const b=r.p+71;
  if(!test(r.slot,b).ok){
   for(const l of linked){
    const prior=read(l);put(l,b+n);
    if(test(r.slot,b).ok)r.linked.push(l);
    put(l,prior);
   }
  }
  put(r.slot,r.p);for(const a of r.linked)put(a,r.p+n);
 }
 const run=call(wire);if(!run.ok)throw Error('relocation');
 const before=Buffer.from(run.bytes.subarray(0,frame.length));
 for(const [a,w] of run.accesses){
  const r=regions.find(r=>a>=r.p&&a<r.p+gap);
  if(r)for(let j=0;j<Math.abs(w);j++){
   const k=a-r.p+j;
   if(w>0){r.reads.add(k);if(!r.writes.has(k))r.early.add(k)}else r.writes.add(k);
  }
 }
 // Identify the terminal effect by use, then infer roles in the dataflow.
 const sinks=regions.filter(r=>r.writes.size&&!r.reads.size);
 if(sinks.length!==1||regions.length!==3)throw Error('unresolved region graph');
 const z=sinks[0],rest=regions.filter(r=>r!==z);
 for(const r of rest){
  const alt=Buffer.from(frame);alt[r.p]^=1;
  const changed=call(wire,alt);
  r.tap=Number(changed.bytes[z.p]!==before[z.p]);
  r.scalar=Number(changed.result!==run.result);
  r.changed=before.subarray(r.p,r.p+gap).compare(frame.subarray(r.p,r.p+gap))!==0;
 }
 // Prefer evidence of a produced value, then a direct dependency, then
 // distinguish a span endpoint and dependencies feeding the scalar result.
 const rank=r=>[+!!r.writes.size,r.tap,-r.linked.length,-r.scalar,-Math.abs(r.reads.size-z.writes.size)];
 const cmp=(a,b)=>{const u=rank(a),v=rank(b);for(let j=0;j<u.length;j++)if(u[j]!==v[j])return v[j]-u[j];return 0};
 const ambiguous=cmp(...rest)===0;
 const [y,x]=rest.sort(cmp);
 const simple=+y.changed>+x.changed?'unique':'tie';
 for(const [r,name] of [[x,'x'],[y,'y'],[z,'z']]){
  field(r.slot,name);
  for(const a of r.linked)field(a,'end');
 }
 for(const a of free){
  const newRun=test(a,1);
  const diff=[...z.writes].filter(j=>newRun.bytes[z.p+j]!==before[z.p+j]);
  if(diff.length!==1)throw Error('unmapped field');
  field(a,'input',diff[0]);
 }
 const relocate=(r,v)=>{const w=Buffer.from(wire);w.writeUInt32LE(v,r.slot);for(const a of r.linked)w.writeUInt32LE(v+n,a);return w};
 const bounds=r=>limits(v=>call(relocate(r,v)).ok,r.p,65535);
 const stats=[x,y,z].map(r=>({slot:r.slot,r:r.reads.size,w:r.writes.size,early:r.early.size}));
 return {ops:ops.sort((a,b)=>a[0]-b[0]),simple,ambiguous,stats,bounds:()=>[x,y,z].map(bounds),
   probe:()=>({idx:idx.length,end:linked.length,
   constraints:ops.filter(([a,w,op])=>['literal','n','end'].includes(op)).map(([a,w,op])=>{
    const val=read(a);return [a,op,val,+test(a,val+1).ok,+test(a,(val-1)>>>0).ok]
   })})};
}
const contracts=['group,opaque,pointer,min,max,calls,changed_only,ambiguous,slots4,slots5,limits4,limits5,tied_lengths'];
const samples=['group,opaque,n,offset,width,expression,i'],checks=['opaque,n,offset,kind,accepted_value,plus_one,minus_one'];
const keys=['group,opaque,exposed_pointer'],failed=['group,opaque,error'];
for(const group of ['training','bank','stress']){
 const names=ids(group);
 for(const [i,id] of names.entries()){
  const reverse=Boolean((i*73+19)%2),api=harness('metered',id,reverse);
  keys.push([group,id,+reverse].join(','));
  try{
   const sig=signature(api),series=[];
   for(let n=4;n<=Math.min(11,sig.hi);n++){
    const row=observe(api,sig,n);series.push(row);
    if(n<6)for(const c of row.probe().constraints)checks.push([id,n,...c].join(','));
    for(const fields of row.ops)samples.push([group,id,n,...fields].join(','));
   }
   const slots=k=>series[k].stats.map(r=>r.slot).join('/'),lim=k=>series[k].bounds().flat().join('/');
   const low=lim(0),high=lim(1);
   contracts.push([group,id,sig.arg,sig.lo,sig.hi,api.calls(),series.every(r=>r.simple==='unique')?1:0,
     series.some(r=>r.ambiguous)?1:0,slots(0),slots(1),low,high,series.map((r,k)=>r.ambiguous?k+4:'').filter(Boolean).join('/')].join(','));
  }catch(error){failed.push([group,id,error.message].join(','))}
 }
}
for(const [name,rows] of Object.entries({contracts,samples,checks,'scoring/order':keys,failed}))
 fs.writeFileSync(name+'.csv',rows.join('\n')+'\n');
console.log({modules:keys.length-1,probed:contracts.length-1,failed:failed.length-1,examples:failed.slice(1,4)});
