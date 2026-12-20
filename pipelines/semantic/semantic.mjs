import fs from 'node:fs'
import assert from 'node:assert/strict'
const names=['resize','photon','A','B','C','D','E',...Array.from({length:12},(_,i)=>'s'+String(i+1).padStart(2,'0'))]
const memory=new WebAssembly.Memory({initial:3}), bytes=new Uint8Array(memory.buffer)
const rng=seed=>()=>{seed^=seed<<13;seed^=seed>>>17;seed^=seed<<5;return seed>>>0}
const rand=rng(4537801), images=[Uint8Array.from(bytes,()=>rand()),bytes.slice(),Uint8Array.from(bytes,(_,i)=>i%13?65+i%26:0)]
let img=-1,fuel,visits,reads,writes,fn,limit
const exhausted={}, env={memory,step(i){if(++visits>limit)throw exhausted;fuel.set(i,(fuel.get(i)||0)+1)},address(a,o,i){
 const addr=(a>>>0)+(o>>>0), [store,len]=fn.access[i-1]
 if(addr+len<=bytes.length)for(let k=addr;k<addr+len;k++)(store?writes:reads).add(k)
 return a
}}
function fmt(x){return Object.is(x,-0)?'-0':String(x)}
function probe(f,args,scene,cap,order,loose=false){
 if(img!==scene){bytes.set(images[scene]);img=scene}
 fn=f;limit=cap;visits=0;fuel=new Map();reads=new Set();writes=new Set()
 let status='ok',locals=args.slice(),result=[]
 try{
 const out=f.run(...order.map(j=>args[j])),a=f.n>1?out:f.n?[out]:[]
 result=a.slice(0,f.r.length).map(fmt)
 f.w.forEach((k,j)=>locals[order[k]]=a[j+f.r.length])
 }catch(e){if(e===exhausted)status='limit';else if(e instanceof WebAssembly.RuntimeError)status='trap';else throw e}
 const wr=[...writes].sort((a,b)=>a-b), effects=[...reads].sort((a,b)=>a-b), post=wr.map(i=>bytes[i])
 for(const i of wr)bytes[i]=images[img][i]
 const state=locals.map((x,i)=>fmt(x))
 const sig=status==='limit'&&!strict?'limit':JSON.stringify([status,status==='ok'?(loose?state.sort():state):[],result,effects,wr,post])
 return {sig,status,multi:[...fuel.values()].some(v=>v>1),read:reads.size,write:writes.size}
}
const split=s=>s?s.split(','):[]
const cast=(x,t)=>t==='i64'?BigInt(x):t==='f32'?Math.fround(x):t==='i32'?x|0:x
const list=[]
for(const name of names){
 const mod=new WebAssembly.Module(fs.readFileSync('pool/'+name+'-tap.wasm')),inst=new WebAssembly.Instance(mod,{env})
 for(const line of fs.readFileSync('pool/'+name+'.tsv','utf8').trimEnd().split('\n').slice(1)){
 const [id,parent,types,writeTypes,results,ops,body]=line.split('\t'),t=split(types),w=split(writeTypes).map(Number),n=split(results).length,r=split(results).slice(0,n-w.length)
 const access=split(ops).map(op=>{const m=op.match(/.(32|64)\.(load|store)(\d*)/);return m?[m[2]==='store',Number(m[3]||m[1])/8]:null})
 const f={id,src:name[0]==='s'?Number(name.slice(1)):0,t,w,n,r,ops,body,access,run:inst.exports[id.split('.')[1]],ord:t.map((_,i)=>i)}
 f.key=[...t].sort().join()+':'+r.join()
 list.push(f)
 }}
let strict=false
const buckets=new Map(), pairs=[], counts={pool:list.length,seed:list.filter(x=>!x.src).length,targets:list.filter(x=>x.src).length,collisions:0,permutations:0,rejected:0,weak:0}
function* perm(f,g,order=[]){
 const i=order.length
 if(i===f.t.length){yield order;return}
 for(const j of f.ord)if((i===j||f.t.length<=5)&&g.t[i]===f.t[j]&&!order.includes(j))yield*perm(f,g,[...order,j])
}
function* cases(f){
 const R=rng(897372)
 const vals=[0,1,2,3,4,7,8,15,16,31,32,63,64,128,255,256,1024,65535,bytes.length-32,bytes.length-1,-1,-2,2147483647,-2147483648]
 for(let i=0;i<vals.length;i++)yield f.t.map(t=>cast(vals[i],t))
 for(let k=0;k<f.t.length;k++)for(const x of [0,1,3,8,32,256,bytes.length-2,-1])yield f.t.map((t,i)=>cast(i===k?x:2,t))
 for(let j=0;j<320;j++)yield f.t.map((t,i)=>cast([R()%10, R()%65, 512+R()%16, i%2?R()%9:256+R()%32,vals[R()%vals.length], R()%2?R()%64:1024+R()%64, R()%2?R()|0:R()%8, 32*(R()%6+1)][j%8],t))
}
function compare(f,g,p){
 let ok=0,trap=0,limited=0,multi=0,load=0,store=0,sample,idx=0
 for(const {args,a,i} of f.reference){
 const scene=i%3,cap=(i+1)%4===0?128:48
 const b=probe(g,args,scene,cap,p)
 if(a.sig!==b.sig){counts.rejected++;return}
 if(a.status==='limit'){limited++;continue}
 if(a.status==='trap'){trap++;continue}
 ok++
 if(a.multi&&b.multi){
 multi++;if(a.read)load++;if(a.write)store++
 if(!sample||a.read+a.write>sample.bytes)sample={args:args.map(fmt),scene,cap,bytes:a.read+a.write}
 }
 }
 if(multi<3||ok<8||([f,g].some(h=>h.ops.includes('load'))&&!load)||([f,g].some(h=>h.ops.includes('store'))&&!store)){counts.weak++;return}
 return {target:f.id,provider:g.id,p,ok,trap,limited,multi,load,store,sample}
}
for(const f of list){

 const key=f.key+'|'+[0,1,2,3,4,8,16,32,64,257,-1].map(x=>probe(f,f.t.map(t=>cast(x,t)),0,12,f.ord,true).sig).join('|')
 const prev=buckets.get(key)||[]
 if(f.src)for(const g of prev)if(g.src<f.src){
 counts.collisions++
 if(!f.reference) {
   f.reference=[...cases(f)].map((args,i)=>({args,i,a:probe(f,args,i%3,(i+1)%4===0?128:48,f.ord)}))
   const normal=f.reference.filter(({a})=>a.status==='ok'),multi=normal.filter(({a})=>a.multi)
   const weight=x=>x.a.status==='ok'?(x.a.multi?100:10)+new Set(x.args).size:0
   f.reference.sort((a,b)=>weight(b)-weight(a))
   f.weak=normal.length<8||multi.length<3||(f.ops.includes('load')&&!multi.some(x=>x.a.read))||(f.ops.includes('store')&&!multi.some(x=>x.a.write))
 }
 if(f.weak){counts.weak++;continue}
 for(const p of perm(f,g)){
 counts.permutations++
 const pair=compare(f,g,p)
 if(pair){pairs.push(pair);break}
 }
 }
 delete f.reference;prev.push(f);buckets.set(key,prev)
}
console.log(counts,pairs.length)
fs.writeFileSync('screen.json',JSON.stringify({counts,pairs},null,2))
strict=true
images.push(Uint8Array.from(bytes,()=>rand()>>>24),Uint8Array.from(bytes,()=>255),Uint8Array.from(bytes,(_,i)=>i%4?0:rand()%128))
function* challenge(f){
 const R=rng(0x314efc8),L=bytes.length
 for(let i=0;i<f.t.length;i++)for(const k of [-65,-33,-25,-17,-13,-9,-8,-4,-2,-1,0,1,7,8])for(const b of [0,L])
 yield f.t.map((t,j)=>cast(i===j?b+k:32,t))
 for(let n=0;n<768;n++){
 const base=R()%8192
 yield f.t.map((t,i)=>cast([base+R()%96, (R()%270)-20, R()|0, R()%2?R()%72:base,base+16*(R()%7), R()%2?L-(R()%200):R()%96, R()%2?R()%5:R()%4096, R()%2?R()%128:-(R()%40)][n%8],t))
 }
}
const accepted=[],rejected=[]
for(const match of pairs){
 const {target,provider,p}=match,f=list.find(x=>x.id===target),g=list.find(x=>x.id===provider)
 let ok=0,trap=0,limited=0,multi=0,bad=null,i=0
 for(const args of challenge(f)){
 const scene=3+i++%3,cap=i%8===0?160:40
 const a=probe(f,args,scene,cap,f.ord),b=probe(g,args,scene,cap,p)
 if(a.sig!==b.sig){bad={args:args.map(fmt),scene,cap,a:a.sig.slice(0,220),b:b.sig.slice(0,220)};break}
 if(a.status==='ok'){ok++;if(a.multi&&b.multi)multi++}else if(a.status==='trap')trap++;else limited++
 }
 if(bad||!multi)rejected.push({target,provider,bad})
 else accepted.push({...match,challenge:{ok,trap,limited,multi}})
}
console.log('accepted',accepted.length,'rejected',rejected.map(x=>x.target))
fs.writeFileSync('validation.json',JSON.stringify({accepted,rejected},null,2))
fs.writeFileSync('validated.sexp','(\n'+accepted.map(({target,provider,p})=>'("'+target+'" "'+provider+'" ('+p.join(' ')+'))').join('\n')+'\n)\n')
