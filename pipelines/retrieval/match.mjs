// No imports from the task module. Only truth tables, IDs and memory are available.
import fs from 'node:fs'
const read=f=>fs.readFileSync(f,'utf8').trim().split('\n')
const funcs=new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync('lib.wasm'))).exports
const masks=[0,1,2,4,8,16,30,29,27,23,15,31]
const targets=JSON.parse(read('set.json')[0]).queries.map(x=>{
 const id=x.split(' ')[0],b=fs.readFileSync(id+'.bin')
 return {id,table:new Int32Array(b.buffer,b.byteOffset,65536),best:{}}
})
const ops={add:(a,b)=>a+b|0,sub:(a,b)=>a-b|0,mul:Math.imul,min:(a,b)=>Math.min(a,b),max:(a,b)=>Math.max(a,b),and:(a,b)=>a&b,or:(a,b)=>a|b,xor:(a,b)=>a^b,shl:(a,b)=>a<<b,shr:(a,b)=>a>>>b|0,sar:(a,b)=>a>>b,lt:(a,b)=>+(a<b),gt:(a,b)=>+(a>b),eq:(a,b)=>+(a===b)}
let sample=[0,65535,0xff,65280,0x55aa,0xaa55,0x10f0,0xf010]
for(let i=0;i<64;i++)sample.push((i*42917+1013)&65535)
const old=sample.slice()
const fixed=old.slice(0,8)
const tests={original:old}
for(let i=0;i<5;i++){
 let seed=i+913,points=new Set(fixed)
 while(points.size<72)points.add((seed=(Math.imul(seed,1664525)+1013904223)>>>0)>>>16)
 tests['random'+i]=[...points]
}
// Per query: cover rare values and rare local transitions, then spread across the plane.
function probes(id,behavior=true){
 const data=new Map(JSON.parse(read(id+'.json')[0])),freq=new Map(),events=new Map()
 const features=[...data].map(([p,v])=>{
   const ev=[1,256,-1,-256].map(d=>Math.abs(d)==1&&(p>>8)!==((p+d)>>8)||!data.has(p+d)?'_':Math.sign(data.get(p+d)-v)).join(',')
   freq.set(v,1+(freq.get(v)||0));events.set(ev,1+(events.get(ev)||0))
   return {p,v,ev,d:512}
 })
 const points=[],seen=new Set(),types=new Set()
 for(let i=0;i<72;i++){
   let score=-1,best
   for(const z of features){
     if(!z.d)continue
     const s=(behavior?(seen.has(z.v)?0:1/Math.sqrt(freq.get(z.v)))+(types.has(z.ev)?0:1/Math.sqrt(events.get(z.ev))):0)+z.d/512
     if(s>score){best=z;score=s}
   }
   const p=fixed[i]??best.p
   points.push(p)
   for(const z of features){
     z.d=Math.min(z.d,Math.abs((z.p>>8)-(p>>8))+Math.abs((z.p&255)-(p&255)))
     if(z.p===p){seen.add(z.v);types.add(z.ev)}
   }
 }
 return points
}
for(const t of targets){
 const probesByArm={...tests,spread:probes(t.id,false),semantic:probes(t.id)}
 const pool=JSON.parse(read(t.id+'.json')[0]).map(x=>x[0])
 for(let i=0;i<5;i++){
   let seed=i+913,points=new Set(fixed)
   while(points.size<72)points.add(pool[(seed=(Math.imul(seed,1664525)+1013904223)>>>0)%pool.length])
   probesByArm['pool'+i]=[...points]
 }
 t.arms=Object.entries(probesByArm).map(([name,ps])=>({name,ps,passed:0,exact:0,rank:null}))
}
const values=[-1,0,1,2,3,4,5,7,8,10,15,16,24,31,32,63,64,127,128,255,256,32768,65535]
const raw=[{s:':x',f:(x,y)=>x},{s:':y',f:(x,y)=>y},...values.map(z=>({s:String(z),f:()=>z}))]
const atoms=[],seen=new Map()
function push(s,f,c=1,m=0){
 const v=Int32Array.from(old,p=>f(p>>>8,p&255)),sig=v.join(',')
 let earlier=seen.get(sig)||[]
 if(earlier.some(q=>!(q&~m)))return
 earlier.push(m);seen.set(sig,earlier)
 atoms.push({s,f,c,m,v})
}
for(const a of raw)push(a.s,a.f,0)
for(const [op,fn] of Object.entries(ops))for(const a of raw)for(const b of raw){
 if(!a.s.startsWith(':')&&!b.s.startsWith(':'))continue
 push('(:'+op+' '+a.s+' '+b.s+')',(x,y)=>fn(a.f(x,y),b.f(x,y)))
}
for(const line of read('lib.csv').slice(1)){
 const [key,,arity,m]=line.split(','),f=funcs[key]
 for(const rev of [false,true]){
  const args=(rev?[raw[1],raw[0]]:[raw[0],raw[1]]).slice(0,+arity)
  while(args.length<+arity)args.push(raw[3])
  push('(:invoke "'+key+'" '+args.map(z=>z.s).join(' ')+')',(x,y)=>f(...args.map(z=>z.f(x,y))),1,+m)
 }
}
const coords=[...new Set(targets.flatMap(t=>t.arms.flatMap(a=>a.ps)))]
for(const a of atoms)a.v=Int32Array.from(coords,p=>a.f(p>>>8,p&255))
for(const t of targets)for(const a of t.arms)a.ix=a.ps.slice(8).map(p=>coords.indexOf(p))
let tried=0
function test(t,a,b,f,expr){
 for(let i=0;i<8;i++)if(f(a.v[i],b.v[i])!==t.table[fixed[i]])return
 let exact
 outer:for(const arm of t.arms){
   for(const i of arm.ix)if(f(a.v[i],b.v[i])!==t.table[coords[i]])continue outer
   arm.passed++
   if(exact===undefined){
     exact=true
     for(let p=0;p<65536;p++)if(f(a.f(p>>>8,p&255),b.f(p>>>8,p&255))!==t.table[p]){exact=false;break}
   }
   if(exact){
     arm.exact++
     if(!arm.rank){arm.rank=arm.passed;arm.expr=expr()}
   }
 }
}
for(const a of atoms)for(const t of targets){
 test(t,a,a,x=>x,()=>a.s)
 test(t,a,a,x=>Math.abs(x)|0,()=>'(:abs '+a.s+')')
}
const key=(u,v,w)=>Math.imul(u,17389)^Math.imul(v,27449)^w
const filters=new Map()
for(const t of targets){
 const val=key(t.table[0],t.table[65535],t.table[255])
 if(!filters.has(val))filters.set(val,[])
 filters.get(val).push(t)
}
for(const [op,f] of Object.entries(ops)){
 for(const a of atoms)for(const b of atoms){
   tried++
   const possible=filters.get(key(f(a.v[0],b.v[0]),f(a.v[1],b.v[1]),f(a.v[2],b.v[2])))
   if(!possible)continue

   for(const t of possible)test(t,a,b,f,()=>'(:'+op+' '+a.s+' '+b.s+')')
 }
}
for(const q of atoms)for(const a of raw)for(const b of raw){
 const f=(x,y)=>q.f(x,y)?a.f(x,y):b.f(x,y)
 const possible=filters.get(key(f(0,0),f(255,255),f(0,255)))
 if(!possible)continue
 if(!a.v)a.v=Int32Array.from(coords,p=>a.f(p>>>8,p&255))
 if(!b.v)b.v=Int32Array.from(coords,p=>b.f(p>>>8,p&255))
 for(const t of possible){
  if(!fixed.every((p,i)=>(q.v[i]?a.v[i]:b.v[i])===t.table[p]))continue
  const r={f,v:q.v.map((v,i)=>v?a.v[i]:b.v[i])}
  test(t,r,r,x=>x,()=>'(:if '+q.s+' '+a.s+' '+b.s+')')
 }
}
const out={atoms:atoms.length,tried,queries:Object.fromEntries(targets.map(t=>[t.id,t.arms.map(({ix,...a})=>a)]))}
fs.writeFileSync('matched.json',JSON.stringify(out))
for(const {name} of targets[0].arms){
 const arms=targets.map(t=>t.arms.find(a=>a.name===name))
 console.log(name,arms.reduce((s,a)=>s+a.passed,0),arms.filter(a=>a.rank).map(a=>[a.rank,a.expr]))
}
