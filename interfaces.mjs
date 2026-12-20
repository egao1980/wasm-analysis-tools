// For trusted two-page integer modules instrumented by wasm-analysis:meter-module.
// No file reads at import time. Each call gets an isolated instance.
const seq=n=>Array.from({length:n},(_,i)=>i);
const root=12288,scratch=4096,origin=4096,gap=1024,ptr=i=>origin+gap*i;
function harness(bytesIn,params,flip){
 let total=0;
 const e=new WebAssembly.Instance(new WebAssembly.Module(bytesIn)).exports;
 const bytes=Buffer.from(e.memory.buffer),events=new Int32Array(e.memory.buffer,73728,12289);
 function invoke(args,wire,base,init){
   total++;bytes.fill(255,0,65536);events[0]=0;
   if(init)init.copy(bytes);
   if(wire)wire.copy(bytes,base);
   const actual=args.map((v,i)=>params[i]==='i64'?BigInt(v):v);
   let ok=true,result;
   try{result=e.f(...(flip?actual.reverse():actual))}
   catch(e){if(!(e instanceof WebAssembly.RuntimeError))throw e;ok=false}
   if(events[0]>=12288)throw Error('observation overflow');
   return {ok,result,bytes,accesses:seq(events[0]).map(i=>[events[1+i]&65535,events[1+i]>>16])};
 }
 return {invoke,get calls(){return total}};
}
function discover(api,params,results){
 const bases=params.map((_,i)=>8192+i*4096);
 const initial=params.map(()=>4);
 const roots={};
 // A candidate address must move an access when individually displaced.
 for(let i=0;i<params.length;i++){
  if(params[i]!=='i32')continue;
  for(const start of [bases,initial]){
   const probe=delta=>api.invoke(start.with(i,bases[i]+delta)).accesses;
   const a=probe(0),b=probe(173);
   if(a.some(([p,w],k)=>p>=bases[i]&&p<bases[i]+4096&&b[k]?.[0]===p+173&&b[k][1]===w)){
     roots[i]=bases[i];break
   }
  }
 }
 const argv=initial.map((v,i)=>roots[i]??v);
 const edges=[];
 const init=Buffer.alloc(65536,255);
 let run=api.invoke(argv,null,0,init);
 // Follow a newly exposed pointer only if relocating it moves another access.
 const tried=new Set();
 for(let depth=0;depth<24;depth++){
   const last=run.ok?run.accesses.find(([a,w])=>w===4&&!tried.has(a)):run.accesses.at(-1);
   if(last)tried.add(last[0]);
   if(!last||last[1]!==4||last[0]>65532)break;
   const [at]=last,prior=init.readUInt32LE(at),to=55296-2048*edges.length;
   const follow=delta=>{init.writeUInt32LE(to+delta,at);return api.invoke(argv,null,0,init)};
   const a=follow(103),b=follow(0);
   if(!b.accesses.some(([x],k)=>x>=to&&x<to+1024&&a.accesses[k]?.[0]===x+103)){init.writeUInt32LE(prior,at);if(run.ok)continue;break}
   edges.push({at,to});run=b;
 }
 if(run.ok){
   const inputs=[],outputs=[],written=new Set();
   params.forEach((t,i)=>{if(i in roots)return;inputs.push({arg:i});if(t==='i64')inputs.push({arg:i,high:true})});
   results.forEach((t,i)=>{outputs.push({ret:i});if(t==='i64')outputs.push({ret:i,high:true})});
   for(const [a,w] of run.accesses){
     if(Math.abs(w)!==4)throw Error('unsupported cell width');
     if(edges.some(e=>e.at===a))continue;
     if(w<0){if(!written.has(a))outputs.push({addr:a});written.add(a)}
     else if(!written.has(a)&&!inputs.some(x=>x.addr===a))inputs.push({addr:a});
   }
   // Repeat with different values. The static lifting path needs stable addresses.
   const alt=Buffer.from(init);for(const v of inputs)if('addr' in v)alt.writeUInt32LE(14281,v.addr);
   const other=api.invoke(argv.map((v,i)=>i in roots?v:13),null,0,alt);
   if(other.ok&&JSON.stringify(other.accesses)===JSON.stringify(run.accesses))
    return {mode:'cells',roots,edges,inputs,outputs};
 }
 // Search for a dimension that changes which cells must be initialized.
 for(const i of Object.keys(roots).map(Number))for(const j of seq(params.length)){
   if(j in roots)continue;
   const args=(p,n)=>argv.with(i,p).with(j,n);
   const accessed=n=>api.invoke(args(root,n)).accesses.some(([a,w])=>a>=root&&a<root+scratch&&w>0);
   if(!accessed(4))continue;
   let cap=8;while(cap<4096&&accessed(cap))cap*=2;
   const [lo,hi]=limits(accessed,4,cap);
   if(hi<11)continue;
   try{
    const series=seq(8).map(k=>observe(api,{args},4+k));
    if(!series.every(v=>v.ops.length))continue;
    return {mode:'series',roots,baseArgs:argv,base:i,dimension:j,lo,hi,series};
   }catch(err){if(err instanceof WebAssembly.RuntimeError)throw err}
 }
 throw Error('unable to construct stable calls');
}
function limits(valid,inside,ceiling){
 let lo=-1,hi=inside;
 while(hi-lo>1){const mid=(hi+lo)>>>1;if(valid(mid))hi=mid;else lo=mid}
 const start=hi;lo=inside;hi=ceiling+1;
 while(hi-lo>1){const mid=(hi+lo)>>>1;if(valid(mid))lo=mid;else hi=mid}
 return [start,lo];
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
 const call=(w,init=null)=>api.invoke(sig.args(root,n),w,root,init);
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

 for(const [a,w] of run.accesses)for(const r of regions){
   if(a>=r.p&&a<r.p+gap)for(let j=0;j<Math.abs(w);j++){
    const k=a-r.p+j;
    if(w>0){r.reads.add(k);if(!r.writes.has(k))r.early.add(k)}else r.writes.add(k);
   }
 }
 const ports=regions.map((r,j)=>{
   field(r.slot,'r'+j);for(const a of r.linked)field(a,'l'+j);
   return {slot:r.slot,read:r.reads.size,write:r.writes.size,early:r.early.size}
 });
 // Keep unconstrained data independent of every other argument until linking.
 for(const w of new Set(free.map(a=>cells.get(a))))
   free.filter(a=>cells.get(a)===w).sort((a,b)=>a-b).forEach((a,i)=>field(a,'payload'+w,i));
 return {ops:ops.sort((a,b)=>a[0]-b[0]),ports};
}

export function probe(bytes,{params,results,reverse=false}){
 const api=harness(bytes,params,reverse);
 try{
  const result=discover(api,params,results);
  return {params,results,...result,calls:api.calls};
 }catch(e){
  if(e.message!=='unable to construct stable calls')throw e;
  return {params,results,mode:'decline',reason:e.message,calls:api.calls};
 }
}

export const values=v=>v===undefined?[]:Array.isArray(v)?v:[v];
export const port=(name,types)=>types.length?'('+name+' '+types.join(' ')+')':'';
export const lit=x=>'i32.const '+x;
export const get=i=>'local.get '+i;
export const signature=o=>port('param',o.params)+port('result',o.results);
export const wrap=(a,b,locals,body)=>[
 '(module (import "wire" "memory" (memory 2 2))',
 '(import "wire" "f" (func $f '+signature(b)+'))',
 '(func (export "run") '+signature(a)+' '+locals,...body,'))'].join('\n');

const sum=(a,b)=>a+' '+lit(b)+' i32.add';
const pack=(a,b)=>a+' i64.extend_i32_u '+b+' i64.extend_i32_u i64.const 32 i64.shl i64.or';
const word=(e,t,h)=>t==='i64'?e+(h?' i64.const 32 i64.shr_u':'')+' i32.wrap_i64':e;
const joined=(types,ports,find,key)=>types.map((t,i)=>{
 const j=ports.findIndex(v=>v[key]===i);
 return t==='i64'?pack(find(j),find(j+1)):find(j);
});
export function fingerprint(e,o){
 if(o.mode!=='cells')throw Error('Expected a fixed cell interface');
 const mem=Buffer.from(e.memory.buffer);
 mem.fill(221,0,65536);
 function sample(base,change){
   const args=o.params.map((t,i)=>o.roots[i]??0);
   o.edges.forEach(v=>mem.writeUInt32LE(v.to,v.at));
   o.inputs.forEach((p,j)=>{
     const v=base+(j===change?431:0);
     if('addr' in p)mem.writeUInt32LE(v,p.addr);
     else if(o.params[p.arg]==='i64')args[p.arg]=BigInt(args[p.arg])|(BigInt(v)<<(p.high?32n:0n));
     else args[p.arg]=v;
   });
   const result=values(e.f(...args));
   return o.outputs.map(p=>'addr' in p?mem.readUInt32LE(p.addr):Number((BigInt(result[p.ret])>>(p.high?32n:0n))&4294967295n));
 }
 const bases=[0,7,5397],uniform=bases.map(v=>sample(v,-1));
 const rank=(arr,feature)=>arr.map((_,i)=>[JSON.stringify(feature(i)),i]).sort(([a],[b])=>a<b?-1:a>b?1:0);
 const outputs=rank(o.outputs,i=>uniform.map(row=>row[i]));
 const inputs=rank(o.inputs,i=>bases.map(v=>{const r=sample(v,i);return outputs.map(([,j])=>r[j])}));
 if([inputs,outputs].some(a=>new Set(a.map(r=>r[0])).size!==a.length))return null;
 return {sample, key:JSON.stringify([inputs,outputs].map(a=>a.map(([sig])=>sig))),inputs:inputs.map(r=>r[1]),outputs:outputs.map(r=>r[1])};
}
function address(o,at){
 const roots=Object.entries(o.roots).map(([j,p])=>[p,get(j)]);
 for(const e of o.edges)roots.push([e.to,locate(e.at)+' i32.load']);
 function locate(a){
  const near=roots.filter(([p])=>a>=p&&a<p+1024).at(-1);
  return near?sum(near[1],a-near[0]):lit(a);
 }
 return locate(at);
}
export function bridge(a,b,u,v){
 if(!u||!v||u.key!==v.key)throw Error('No unambiguous matching fingerprint');
 const body=[],tmp=a.params.length,rs=tmp+a.inputs.length,os=rs+b.results.length;
 const link=(from,to,index)=>to[from.indexOf(index)];
 const take=j=>get(tmp+link(v.inputs,u.inputs,j));
 const give=j=>get(os+link(u.outputs,v.outputs,j));
 a.inputs.forEach((p,i)=>body.push(('addr' in p?address(a,p.addr)+' i32.load':word(get(p.arg),a.params[p.arg],p.high))+' local.set '+(tmp+i)));
 body.push('i32.const 65536 i32.const 0 i32.const 65536 memory.copy');
 b.edges.forEach(e=>body.push(lit(e.at)+' '+lit(e.to)+' i32.store'));
 b.inputs.forEach((p,i)=>{if('addr' in p)body.push(lit(p.addr)+' '+take(i)+' i32.store')});
 const args=joined(b.params,b.inputs,j=>j<0?'i32.const 0':take(j),'arg');
 body.push(...args.map((v,i)=>i in b.roots?lit(b.roots[i]):v),'call $f');
 seq(b.results.length).reverse().forEach(i=>body.push('local.set '+(rs+i)));
 b.outputs.forEach((p,i)=>body.push(('addr' in p?lit(p.addr)+' i32.load':word(get(rs+p.ret),b.results[p.ret],p.high))+' local.set '+(os+i)));
 body.push('i32.const 0 i32.const 65536 i32.const 65536 memory.copy','i32.const 65536 i32.const 0 i32.const 65536 memory.fill');
 a.outputs.forEach((p,i)=>{if('addr' in p)body.push(address(a,p.addr)+' '+give(i)+' i32.store')});
 body.push(...joined(a.results,a.outputs,give,'ret'));
 const locals=port('local',[...a.inputs.map(()=>'i32'),...b.results,...b.outputs.map(()=>'i32')]);
 return wrap(a,b,locals,body);
}
