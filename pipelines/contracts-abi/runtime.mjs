// Contract predictions are fitted from instrumented executions only.
// No prior output equation, comparison key or expected pointer bounds.
import fs from 'node:fs';
function read(f){
 const [h,...rows]=fs.readFileSync(f+'.csv','utf8').trim().split('\n');
 return rows.map(row=>Object.fromEntries(row.split(',').map((x,i)=>[h.split(',')[i],x])));
}
const mod=p=>new WebAssembly.Module(fs.readFileSync(p+'.wasm'));
const meta=new Map(read('contracts').map(r=>[r.opaque,r]));
const shuffle=new Map(read('scoring/order').map(r=>[r.opaque,+r.exposed_pointer]));
const adapters=new Map();
function instantiate(row,tag,meter=true){
 const e=new WebAssembly.Instance(mod((meter?'metered':row.group)+'/'+row.opaque)).exports;
 const memory=e.memory;
 // This is the same sealed call interface as in the first stage.
 const f=shuffle.get(row.opaque)?(a,b)=>e.f(b,a):e.f;
 if(!adapters.has(tag))adapters.set(tag,mod('adapters/'+tag));
 const run=new WebAssembly.Instance(adapters.get(tag),{wire:{memory,f}}).exports.run;
 const mem=Buffer.from(memory.buffer,0,65536),events=new Int32Array(memory.buffer,73728,12289);
 return (p,n,init,collect=false)=>{
  init.copy(mem);events[0]=0;
  let result;
  try{result=run(p[0],p[1],n,p[2])[0]}
  catch(err){if(err instanceof WebAssembly.RuntimeError)return null;throw err}
  const stats=[];
  if(collect){
   if(events[0]>=12288)throw Error('observation overflow '+row.opaque+' n='+n);
   for(const base of p){
    const written=new Set();let r=0,w=0,prior=0;
    for(let i=0;i<events[0];i++){
     const a=(events[i+1]&65535)-base,d=(events[i+1]>>16);
     if(a<0||a>=1024)continue;
     if(d>0){r=Math.max(r,a+d);for(let j=a;j<a+d;j++)if(!written.has(j))prior=Math.max(prior,j+1)}
     else{w=Math.max(w,a-d);for(let j=a;j<a-d;j++)written.add(j)}
    }
    stats.push(r,w,prior);
   }
  }
  return {result,stats,mem};
 };
}
const p=[18432,32768,49152];
function init(n,pattern,seed){
 const buf=Buffer.alloc(65536,193);let state=16391+seed*83+123*n+pattern;
 const next=()=>((state=(state*48271)%2147483647)>>>9)&255;
 for(const addr of p)for(let i=0;i<512;i++){
  let b=next();
  if(addr===p[0])switch(pattern){
   case 1:b=0;break;case 2:b=255;break;
   case 3:b=Buffer.from('1ABc 19!')[i%8];break;
   case 4:b=i%4?next()%254:255;break;
   case 5:b=i%3?48+i%10:0;break;
  }
  buf[addr+i]=b;
 }
 return buf;
}
function cases(ns,patterns,seed){
 return ns.flatMap(n=>patterns.map(t=>({n,buf:init(n,t,seed)})));
}
const train=cases([4,5,6,7,8,9,10,11],[0,1,2,3],7);
const hold=cases([0,1,2,3,12,15,16,17,23,31,32,47,63,64],[0,1,2,4,5],195);
function trace(call,cases){
 return cases.map(({n,buf})=>{
  const {mem,result,stats}=call(p,n,buf,true);
  const samples=Array.from({length:n},(_,j)=>[buf[p[0]+j],buf[p[1]+j],mem[p[1]+j],mem[p[2]+j]]);
  return {n,samples,stats,result};
 });
}
const models=[];
for(let a=-4;a<=4;a++)for(let b=-4;b<=4;b++)for(let c=-4;c<=4;c++)models.push([a,b,c]);
const weight=arr=>arr.reduce((t,c)=>t+Math.abs(c),0);
models.sort((a,b)=>weight(a)-weight(b));
const residual=([a,b,c],[x,y0,y1,z])=>(z-a*x-b*y0-c*y1)&255;
function infer(data){
 const points=data.flatMap(t=>t.samples);
 const fit=models.find(m=>points.every(r=>residual(m,r)===residual(m,points[0])));
 return fit&&[...fit,residual(fit,points[0])];
}

function role([r,w,e]){return !w?(r?'read':'unused'):e?'read-write':r?'write-readback':'write'}
function alias(call,cases){
 let bad=0,trap=0;
 for(const {n,buf} of cases){
  const same=Buffer.from(buf);same.copy(same,p[1],p[0],p[0]+512);
  const a=call(p,n,same),y=Buffer.from(a.mem.subarray(p[1],p[1]+512)),z=Buffer.from(a.mem.subarray(p[2],p[2]+512));
  const b=call([p[0],p[0],p[2]],n,same);
  if(!b)trap++;
  if(!b||a.result!==b.result||!b.mem.subarray(p[0],p[0]+512).equals(y)||!b.mem.subarray(p[2],p[2]+512).equals(z))bad++;
 }
 return [bad,trap];
}

export {read,instantiate,p,init,train,hold,trace,infer,residual,alias,meta};
