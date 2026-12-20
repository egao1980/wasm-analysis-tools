// No imports from the task module. Only truth tables, IDs and memory are available.
import fs from 'node:fs'
const read=f=>fs.readFileSync(f,'utf8').trim().split('\n')
const funcs=new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync('bank/blind.wasm'))).exports
const masks=[0,1,2,4,8,16,30,29,27,23,15,31]
const targets=read('checks/observations.txt').map(x=>{
 const id=x.split(' ')[0],b=fs.readFileSync('checks/'+id+'.bin')
 return {id,table:new Int32Array(b.buffer,b.byteOffset,65536),best:{}}
})
const ops={add:(a,b)=>a+b|0,sub:(a,b)=>a-b|0,mul:Math.imul,min:(a,b)=>Math.min(a,b),max:(a,b)=>Math.max(a,b),and:(a,b)=>a&b,or:(a,b)=>a|b,xor:(a,b)=>a^b,shl:(a,b)=>a<<b,shr:(a,b)=>a>>>b|0,sar:(a,b)=>a>>b,lt:(a,b)=>+(a<b),gt:(a,b)=>+(a>b),eq:(a,b)=>+(a===b)}
const sample=[0,65535,0xff,65280,0x55aa,0xaa55,0x10f0,0xf010]
for(let i=0;i<64;i++)sample.push((i*42917+1013)&65535)
const values=[-1,0,1,2,3,4,5,7,8,10,15,16,24,31,32,63,64,127,128,255,256,32768,65535]
const raw=[{s:':x',f:(x,y)=>x},{s:':y',f:(x,y)=>y},...values.map(z=>({s:String(z),f:()=>z}))]
const atoms=[],seen=new Map()
function push(s,f,c=1,m=0){
 const v=Int32Array.from(sample,p=>f(p>>>8,p&255)),sig=v.join(',')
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
for(const line of read('bank/blind.csv').slice(1)){
 const [key,,arity,m]=line.split(','),f=funcs[key]
 for(const rev of [false,true]){
  const args=(rev?[raw[1],raw[0]]:[raw[0],raw[1]]).slice(0,+arity)
  while(args.length<+arity)args.push(raw[3])
  push('(:invoke "'+key+'" '+args.map(z=>z.s).join(' ')+')',(x,y)=>f(...args.map(z=>z.f(x,y))),1,+m)
 }
}
let tried=0,shortlisted=0,verified=0
function match(t,c,m,f,expr){
 if(!masks.some(k=>!(m&~k)&&(!t.best[k]||t.best[k].c>c)))return
 for(const p of sample)if(f(p>>>8,p&255)!==t.table[p])return
 shortlisted++
 for(let p=0;p<65536;p++)if(f(p>>>8,p&255)!==t.table[p])return
 verified++
 for(const k of masks)if(!(m&~k)&&(!t.best[k]||t.best[k].c>c))t.best[k]={c,s:expr()}
}
for(const a of atoms){
 for(const t of targets) {
   match(t,a.c,a.m,a.f,()=>a.s)
   match(t,a.c+1,a.m,(x,y)=>Math.abs(a.f(x,y))|0,()=>'(:abs '+a.s+')')
 }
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
   for(const t of possible){
     let ok=true
     for(let j=0;j<sample.length;j++)if(f(a.v[j],b.v[j])!==t.table[sample[j]]){ok=false;break}
     if(ok)match(t,a.c+b.c+1,a.m|b.m,(x,y)=>f(a.f(x,y),b.f(x,y)),()=>'(:'+op+' '+a.s+' '+b.s+')')
   }
 }
}
for(const q of atoms)for(const a of raw)for(const b of raw){
 const f=(x,y)=>q.f(x,y)?a.f(x,y):b.f(x,y)
 const possible=filters.get(key(f(0,0),f(255,255),f(0,255)))
 if(possible)for(const t of possible)match(t,q.c+1,q.m,f,()=>'(:if '+q.s+' '+a.s+' '+b.s+')')
}
const results=[]
for(const t of targets)for(const k of masks)if(t.best[k])results.push('('+k+' "'+t.id+'" '+t.best[k].c+' '+t.best[k].s+')')
fs.writeFileSync('checks/solves.sexp',results.join('\n')+'\n')
const stats={atoms:atoms.length,binaryPairs:tried,shortlisted,verified,solved:Object.fromEntries(masks.map(m=>[m,targets.filter(t=>t.best[m]).map(t=>t.id)]))}
fs.writeFileSync('checks/blind.json',JSON.stringify(stats,null,2)+'\n')
console.log(stats)
