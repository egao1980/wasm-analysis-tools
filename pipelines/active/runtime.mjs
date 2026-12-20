import {readFileSync as read,writeFileSync as write} from 'node:fs'
import {createHash} from 'node:crypto'
import {execFileSync} from 'node:child_process'
import assert from 'node:assert/strict'
const hash=b=>createHash('sha256').update(b).digest('hex')
const json=f=>JSON.parse(read(f+'.json'))
const save=(f,x)=>write(f+'.json',JSON.stringify(x,null,2)+'\n')
const section='cl.memory.v1'
const uleb=n=>n<128?[n]:[(n&127)|128,...uleb(n>>>7)]
function packageImage(core,index){
 const title=Buffer.from(section)
 const bytes=Buffer.concat([Buffer.from(uleb(title.length)),title,Buffer.from(JSON.stringify(index))])
 return Buffer.concat([core,Buffer.from([0,...uleb(bytes.length)]),bytes])
}
function load(bytes){
 const m=new WebAssembly.Module(bytes)
 assert.deepEqual(WebAssembly.Module.imports(m),[])
 const index=JSON.parse(Buffer.from(WebAssembly.Module.customSections(m,section)[0]))
 return {index,f:new WebAssembly.Instance(m).exports}
}
const all=(fn)=>{for(let p=0;p<65536;p++)fn(p>>>8,p&255,p)}
const points=[0,65535,255,65280,...Array.from({length:60},(_,i)=>(i*42917+1013)&65535)]
function summarize(f){
 const data=Buffer.alloc(65536*4)
 let min=Infinity,max=-Infinity,xChanges=0,yChanges=0
 all((x,y,p)=>{
   const v=f(x,y);data.writeInt32LE(v,p*4)
   min=Math.min(min,v);max=Math.max(max,v)
   if(x&&v!==data.readInt32LE((p-256)*4))xChanges++
   if(y&&v!==data.readInt32LE((p-1)*4))yChanges++
 })
 return {fingerprint:points.map(p=>data.readInt32LE(4*p)),min,max,xChanges,yChanges,behaviorHash:hash(data)}
}
function ingest(){
 const sources=json('annotations'),bytes=read('memory-core.wasm')
 const f=new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports
 const entries=read('checks/extracted.tsv','utf8').trim().split('\n').map(line=>{
   const [name,id,ops,expression]=line.split('\t')
   const info={name,origin:id,kind:id===name?'root':'subexpression',ops:+ops,expression,...summarize(f[name])}
   if(name===id){
     const src=sources.find(s=>s.id===id),raw=read(src.file+'.wasm')
     assert.equal(hash(raw),src.sha256)
     const impl=new WebAssembly.Instance(new WebAssembly.Module(raw),{env:{memory:new WebAssembly.Memory({initial:1})}}).exports
     all((x,y)=>assert.equal(f[name](x,y),impl[src.entry](x,y)))
     info.evidence='matches admitted original on 65536 inputs'
   }else info.evidence='enumerated behavior, no independent specification'
   return info
 })
 const index={schema:section,generation:1,contract:{inputs:['u8','u8'],result:'i32',abi:'(i32,i32)->i32',effects:'pure, no imports or linear memory'},points,sources,entries}
 const image=packageImage(bytes,index)
 load(image);write('memory-v1.wasm',image);save('memory-v1',index)
}
function resolve(image,goal){
 const {index,f}=image
 const signature=index.points.map(p=>goal(p>>>8,p&255))
 const matches=index.entries.filter(r=>r.fingerprint.every((v,i)=>v===signature[i]))
 for(const r of matches){
   let ok=true
   all((x,y)=>{if(goal(x,y)!==f[r.name](x,y))ok=false})
   if(ok)return {name:r.name,shortlist:matches.length,checked:65536}
 }
 return null
}
ingest()
if(process.argv.includes('--ingest'))process.exit()
const first=read('memory-v1.wasm')
let live=load(first)
const feedback=new Map()
// Simulated hot tile-map workload. Profile the second argument at the host boundary.
const entry='t20'
function dispatch(x,y){
 feedback.set(y,(feedback.get(y)||0)+1)
 return live.f[entry](x,y)
}
for(let i=0;i<4096;i++)dispatch(i&255,i%8===0?i&255:37)
const [y,hits]=[...feedback].sort((a,b)=>b[1]-a[1])[0]
assert.ok(hits>=3072)
write('checks/profile.sexp','("'+entry+'" '+y+')\n')
if(!process.argv.includes('--existing'))execFileSync('sh',['stage.sh','8'],{stdio:'inherit'})
const [generic,guarded,choice]=read('checks/decision.txt','utf8').trim().split(' ').map(Number)
const next=structuredClone(live.index)
next.generation++
next.parent=hash(first)
next.optimization={entry,y,hits,calls:4096,generic,guarded,choice,objective:'hot path expression operations plus two guard units',fallback:'fallback'}
const candidate=packageImage(read('replacement.wasm'),next)
function admit(b){
 const after=load(b)
 assert.equal(after.index.parent,hash(first))
 for(const {name} of live.index.entries)all((x,y)=>assert.equal(after.f[name](x,y),live.f[name](x,y)))
 all((x,y)=>assert.equal(after.f.fallback(x,y),live.f[entry](x,y)))
 return after
}
const prior=live
live=admit(candidate)
write('memory-v2.wasm',candidate);save('memory-v2',next)
for(let i=0;i<256;i++)assert.equal(dispatch(i,y),prior.f[entry](i,y))
// Cold restart with no task names or source expressions in the retrieval query.
const reboot=load(read('memory-v2.wasm'))
const request=(x,y)=>x+2*y
const found=resolve(reboot,request)
assert.ok(found)
const blend=(x,y)=>Math.floor(reboot.f[found.name](x,y)/3)
all((x,y)=>assert.equal(blend(x,y),Math.floor((x+2*y)/3)))
// Test that a fingerprint collision cannot pass admission.
const unseen=Array.from({length:65536},(_,p)=>p).find(p=>!points.includes(p))
assert.equal(resolve(reboot,(x,y)=>request(x,y)+Number(x*256+y===unseen)),null)
const receipt={...next.optimization,roots:next.sources.length,fragments:next.entries.length-next.sources.length,verifiedExports:next.entries.length,found,collisionRejected:true,firstBytes:first.length,secondBytes:candidate.length}
save('checks/runtime',receipt)
console.log(receipt)
