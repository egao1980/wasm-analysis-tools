// Inputs are anonymous (packed coordinate, output) pairs. No application identifiers.
import fs from 'node:fs'
const load=f=>JSON.parse(fs.readFileSync(f+'.json'))

const dense=process.argv.includes('--dense')
const masks=[0,1,2,4,8,16,30,29,27,23,15,31]
const library=process.argv.includes('--plain')?{}:new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync('blind/lib.wasm'))).exports
const records=process.argv.includes('--plain')?[]:fs.readFileSync('blind/lib.csv','utf8').trim().split('\n').slice(1).map(line=>{
 const [id,,arity,mask]=line.split(',')
 return {id,n:+arity,m:+mask,f:library[id]}
})
const ops={add:(a,b)=>a+b|0,sub:(a,b)=>a-b|0,mul:Math.imul,min:(a,b)=>Math.min(a,b),max:(a,b)=>Math.max(a,b),and:(a,b)=>a&b,or:(a,b)=>a|b,xor:(a,b)=>a^b,shl:(a,b)=>a<<b,shr:(a,b)=>a>>>b|0,sar:(a,b)=>a>>b,lt:(a,b)=>+(a<b),gt:(a,b)=>+(a>b),eq:(a,b)=>+(a===b)}
ops.if=(c,a,b)=>c?a:b
ops.abs=a=>Math.abs(a)|0
const ar=Array.isArray, range=n=>Array.from({length:n},(_,i)=>i), byte=range(256)
const cost=e=>ar(e)?1+e.slice(1).reduce((n,x)=>n+cost(x),0):0
const sexp=e=>ar(e)?'('+(e[0][0]==='d'?':invoke "'+e[0]+'"':':'+e[0])+' '+e.slice(1).map(sexp).join(' ')+')':typeof e==='number'?String(e):':'+e
function emit(e){
 if(!ar(e))return e==='x'?p=>p>>>8:e==='y'?p=>p&255:()=>e
 const fn=ops[e[0]]||library[e[0]], [a,b,c]=e.slice(1).map(emit)
 return c?p=>fn(a(p),b(p),c(p)):b?p=>fn(a(p),b(p)):p=>fn(a(p))
}
const probes=[0,65535,255,65280,0x55aa,0xaa55,...range(16).map(i=>(i*42917+1013)&65535)]
const memo=new Map()
function cover(e){
 if(!ar(e))return masks.map(()=>e)
 const key=sexp(e)
 if(memo.has(key))return memo.get(key)
 const kids=e.slice(1).map(cover)
 const best=masks.map((m,i)=>[e[0],...kids.map(z=>z[i])])
 memo.set(key,best)
 if(cost(e)<2)return best
 const nodes=new Map()
 const target=emit(e),points=probes.slice(),unique=new Set()
 const out=new Int32Array(65536)
 for(let p=0;p<65536;p++){
   const v=out[p]=target(p)
   if(unique.size<64&&!unique.has(v)){unique.add(v);points.push(p)}
 }
 // Pick a witness where each potential argument differs, including rare predicates.
 points.push(...byte.flatMap(i=>[i,i<<8,i*257,(i<<8)|(255-i)]))
 function visit(t){
   if(nodes.has(sexp(t)))return
   const fn=emit(t)
   nodes.set(sexp(t),{t,fn,v:points.map(fn),maps:cover(t)})
   if(ar(t))t.slice(1).forEach(visit)
 }
 e.slice(1).forEach(visit);visit(0)
 const zero=nodes.get('0'),fn=p=>out[p],v=points.map(fn)
 const limit=cost(e)
 const inputs=[...nodes.values()].sort((a,b)=>cost(a.t)-cost(b.t)).slice(0,14)
 for(const a of inputs)for(const b of inputs){
   if(1+cost(a.t)+cost(b.t)>=limit)continue
   candidate:for(const {n,id,m,f} of records){
     if(n===1&&b!==zero)continue
     for(let i=0;i<probes.length;i++)if(f(a.v[i],b.v[i],0)!==v[i])continue candidate
     if(!best.some((z,i)=>!(m&~masks[i])&&1+cost(a.maps[i])+cost(b.maps[i])<cost(z)))continue
     for(let i=probes.length;i<v.length;i++)if(f(a.v[i],b.v[i],0)!==v[i])continue candidate
     const improved=[]
     masks.forEach((mask,i)=>{
       if(m&~mask)return
       const q=[id,...[a.maps[i],b.maps[i],0].slice(0,n)]
       if(cost(q)<cost(best[i]))improved.push([i,q])
     })
     if(!improved.length)continue
     for(let p=0;p<65536;p++)if(f(a.fn(p),b.fn(p),0)!==fn(p))continue candidate
     for(const [i,q] of improved)best[i]=q
   }
 }
 return best
}
const syntax=true,plain=process.argv.includes('--plain')
const terms=syntax?fs.readFileSync('blind/terms.txt','utf8').trim().split('\n').map(line=>
 JSON.parse(line.toLowerCase().replaceAll('(','[').replaceAll(')',']').replace(/:(\w+)/g,'"$1"').replaceAll(' ',','))):[]
function structural(e){
 if(!ar(e))return e
 const key=sexp(e)
 if(syntacticCache.has(key))return syntacticCache.get(key)
 let best=[e[0],...e.slice(1).map(structural)]
 const nodes=new Map()
 function visit(t){nodes.set(sexp(t),t);if(ar(t))t.slice(1).forEach(visit)}
 e.slice(1).forEach(visit);visit(0)
 const allowed=[...nodes.values()].sort((a,b)=>cost(a)-cost(b)).slice(0,14).map(sexp)
 for(const [i,term] of terms.entries()){
   const env={z:0}
   function unify(a,b){
     if(typeof a==='number')return a===b
     if(ar(a))return ar(b)&&a.length===b.length&&a[0]===b[0]&&a.slice(1).every((q,j)=>unify(q,b[j+1]))
     if(!(a in env))env[a]=b
     return sexp(env[a])===sexp(b)&&allowed.includes(sexp(b))
   }
   if(!unify(term,e))continue
   const args=[env.x??0,env.y??0,0].slice(0,records[i].n)
   if(1+args.reduce((s,v)=>s+cost(v),0)>=cost(e))continue
   const q=[records[i].id,...args.map(structural)]
   if(cost(q)<cost(best))best=q
 }
 syntacticCache.set(key,best)
 return best
}

const syntacticCache=new Map()
const trials=load('checks/transcripts'),forms=[],seen=new Map()
for(const t of trials){
 if(t.e==null)continue
 const {arm,id,e}=t
 let plan=e
 if(arm==='structural')plan=structural(e)
 if(['base','shuffled','semantic'].includes(arm))plan=cover(e)[arm==='base'?0:masks.indexOf(31)]
 const f=emit(plan)
 for(const [p,v] of t.queries)if(f(p)!==v)throw Error('Inconsistent plan')
 const signature=id+' '+sexp(plan)
 if(!seen.has(signature)){
   const n=100+forms.length
   forms.push({n,id,plan,ops:cost(plan),expr:sexp(plan)})
   seen.set(signature,n)
 }
 t.nPlan=seen.get(signature)
}
fs.writeFileSync('checks/solves.sexp',forms.map(({n,id,ops,expr})=>'('+n+' "'+id+'" '+ops+' '+expr+')').join('\n')+'\n')
fs.writeFileSync('checks/forms.json',JSON.stringify(forms,null,2)+'\n')
fs.writeFileSync('checks/trials.json',JSON.stringify(trials.map(({e,queries,...row})=>row),null,2)+'\n')
console.log(forms.length,'distinct candidates from',trials.filter(t=>t.nPlan).length,'submissions')
