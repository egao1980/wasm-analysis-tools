// Descriptive retrieval test on the closed set of emitted integer-only test modules.
import fs from 'node:fs'
import assert from 'node:assert/strict'
const read=f=>fs.readFileSync(f)
const {points}=JSON.parse(read('memory-v1.json'))
function grams(seq){
 const v=new Map()
 for(let k=1;k<=3;k++)for(let i=k;i<=seq.length;i++){
   const key=seq.slice(i-k,i).join('/')
   v.set(key,(v.get(key)||0)+1)
 }
 const length=Math.sqrt([...v.values()].reduce((s,x)=>s+x*x,0))
 for(const [k,n] of v)v.set(k,n/length)
 return v
}
function dot(a,b){
 let s=0
 for(const [k,n] of a)s+=n*(b.get(k)||0)
 return +s.toFixed(12)
}
function bodies(buf){
 let i=8
 function leb(){
   let k=0,v=0,c
   do{c=buf[i++];v|=(c&127)<<k;k+=7}while(c&128)
   return v
 }
 while(i<buf.length){
   const kind=buf[i++],n=leb()
   if(kind===10)return Array.from({length:leb()},()=>{
     const size=leb(),body=buf.subarray(i,i+size);i+=size
     return [...body]
   })
   i+=n
 }
 throw Error('No code')
}
function index(file){
 const b=read(file+'.wasm'),wat=read(file+'.wat').toString(),bin=bodies(b)
 const f=new WebAssembly.Instance(new WebAssembly.Module(b),{env:{memory:new WebAssembly.Memory({initial:1})}}).exports
 const text=[...wat.matchAll(/^  \(func [^\n]*\n([\s\S]*?)^  \)$/gm)].map(m=>m[1].trim().split('\n').map(x=>x.trim()))
 assert.equal(text.length,bin.length)
 function tokens(i,inline,ancestors=[]){
   assert.ok(!ancestors.includes(i))
   return text[i].flatMap(op=>{
     const m=op.match(/^call (\d+)$/)
     if(!m)return [op]
     return inline?['call.begin',...tokens(+m[1],true,[...ancestors,i]),'call.end']:['call']
   })
 }
 const exports={}
 for(const [,id,k] of wat.matchAll(/\(export "([^"]+)" \(func (\d+)\)\)/g)){
   if(id==='run')continue
   exports[id]={binary:grams(bin[k]),wat:grams(tokens(+k,false)),linked:grams(tokens(+k,true)),behavior:points.map(p=>f[id](p>>>8,p&255,0)),fn:f[id]}
 }
 return exports
}
const catalog=index('bank/blind')
const roots=JSON.parse(read('annotations.json'))
for(const r of roots)catalog[r.id]=index(r.file).apply
const {forms}=JSON.parse(read('results.json'))
const results=[]
for(const {id,path,pass} of forms){
 if(!pass||roots.some(r=>r.file===path))continue
 const q=index(path).apply,row={path,target:id}
 for(const metric of ['binary','wat','linked','behavior','hybrid']){
   const matches=k=>q.behavior.reduce((n,v,i)=>n+(v===catalog[k].behavior[i]),0)
   const score=k=>metric==='hybrid'?matches(k)*2+dot(q.wat,catalog[k].wat):metric==='behavior'?matches(k):dot(q[metric],catalog[k][metric])
   const ranked=Object.keys(catalog).map(k=>({k,s:score(k)})).sort((a,b)=>b.s-a.s)
   const gold=ranked.find(r=>r.k===id)
   // Use the last position of a tied group, avoiding lucky insertion order.
   row[metric]=ranked.filter(r=>r.s>=gold.s).length
   if(metric==='behavior'){
     const hits=ranked.filter(r=>r.s===points.length)
     row.collisions=0
     for(const {k} of hits){
       let exact=true
       for(let p=0;p<65536;p++)if(q.fn(p>>>8,p&255)!==catalog[k].fn(p>>>8,p&255,0)){exact=false;break}
       if(!exact)row.collisions++
       if(k===id)assert.ok(exact)
     }
   }
 }
 results.push(row)
}
const summary=Object.fromEntries(['binary','wat','linked','behavior','hybrid'].map(k=>[k,[1,5,10].map(c=>results.filter(r=>r[k]<=c).length)]))
const stats={candidates:Object.keys(catalog).length,summary,results}
fs.writeFileSync('search.json',JSON.stringify(stats,null,2)+'\n')
console.log(stats.candidates,summary);console.table(results)
