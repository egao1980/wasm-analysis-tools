import {readFileSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const read=n=>readFileSync(new URL(n,import.meta.url));
for(const line of read('bank.sha256').toString().trim().split('\n')){
 const [sum,file]=line.split('  ');assert.equal(createHash('sha256').update(read(file.replace('heldout/',''))).digest('hex'),sum);
}
const load=n=>new WebAssembly.Instance(new WebAssembly.Module(read(n+'.wasm'))).exports;
const tsv=n=>read(n+'.tsv').toString().trim().split('\n').slice(1).map(l=>l.split('\t'));
const bank=Object.fromEntries(['expressions','catalog','shared','fragments','closed'].map(n=>[n,load('bank/'+n)]));
const D=load('shapes'),P=load('probes'),rows=tsv('shapes').map(([id,t,result,ops,sites,source,wat])=>({id,types:t.split(','),result,ops,sites,source,wat,fn:D['f'+id]}));
const index=new Map();
for(const group of ['expressions','catalog'])for(const r of tsv('bank/'+group)){
 const [i,params,result,ops]=r,wat=r.at(-1),id=group+'.f'+i;
 index.set(params+';'+result+';'+wat,{types:params.split(','),result,ops,wat,id,fn:bank[group]['f'+i]});
}
let state=1739;
const rand=()=>state=(1664525*state+1013904223)>>>0;
const view=new DataView(new ArrayBuffer(8));
const u64=()=>(BigInt(rand())<<32n)|BigInt(rand());
const f32=()=>{view.setUint32(0,rand());return view.getFloat32(0)};
const f64=()=>{view.setBigUint64(0,u64());return view.getFloat64(0)};
const edge=[0,1,-1,2,-2,3,4,5,7,8,9,10,11,12,15,16,17,31,32,33,63,64,65,127,128,129,254,255,256,257,1023,1024,0x7fffffff,0x80000000,0xffff0000,0x00ff00ff,0x55555555,0xaaaaaaaa];
const vals=(i,j)=>{const x=edge[(i+7*j)%edge.length],first=i<edge.length;
 const n=(j===0 && first)?x:rand();return {i32:n|0,i64:first?BigInt(x):u64(),f32:first?[0,-0,1,-1,Infinity,-Infinity,NaN,.25,-.5,1.5,2,-3,255,256][(i+3*j)%14]:i%2?f32():Math.fround((rand()|0)/2**28),f64:first?[0,-0,1,-1,Infinity,-Infinity,NaN,.25,-.5,1.5,2,-3,255,256][(i+3*j)%14]:i%2?f64():(rand()|0)/2**28};};
function perms(a){return a.length?a.flatMap((e,i)=>perms(a.filter((_,j)=>i!==j)).map(t=>[e,...t])):[[]]}
function patterns(n){return Array.from({length:n},(_,i)=>[0,1,2].map(j=>vals(i,j)))}
function correlated(){
 const related=[];
 for(const v of [...edge, ...Array.from({length:32},(_,k)=>1<<k)]){
  for(const d of [-32,-16,-8,-4,-2,-1,0,1,2,4,8,16,32]){
   for(const order of [[v,v+d,v],[v+d,v,v],[v,v,v+d],[0,v,v+d],[v,v+d,0],[v,0,v+d]])related.push(order.map(z=>({i32:z|0,i64:BigInt(z),f32:Math.fround(z),f64:z})));
  }
 }
 return related;
}
const pilot=patterns(112), more=[...correlated(),...patterns(8192)];
function sig(k,p,tests=pilot){
 const x=tests.map(xs=>k.fn(...p.map((j,i)=>xs[j][k.types[i]])));
 const raw=x.map(y=>Object.is(y,-0)?'-0':String(y));
 if(new Set(raw).size<2)return null;
 return k.result+'|'+raw.join('/');
}

const sites=tsv('probes');
for(const [name,id,parent,source,fn] of sites){
 const args=rows[id].types, f=bank[source][fn];
 for(let n=0;n<4096;n++){
  const inputs=(n<112?pilot[n]:more[n+5350]);
  const x=args.map((t,i)=>inputs[i][t]);
  assert.equal(P[name](...x),f(...x),name);
 }
}
console.log('Exact shape locations',sites.length,'calls',sites.length*4096);
const groups=new Map();
for(const k of rows.filter(o=>!o.source)){
 const s=sig(k,k.types.map((_,i)=>i));
 if(s)groups.set(s,[...(groups.get(s)||[]),k]);
}
const found=[],proposed=new Set();
for(const v of index.values()){
 for(const p of perms(v.types.map((_,i)=>i))){
  const hits=groups.get(sig(v,p))||[];
  for(const u of hits){
   if(u.types.length!==v.types.length||!v.types.every((t,i)=>t===u.types[p[i]]))continue;
   const diff=more.find(xs=>!Object.is(u.fn(...u.types.map((t,i)=>xs[i][t])),v.fn(...v.types.map((t,i)=>xs[p[i]][t]))));
   if(!diff)proposed.add(u.id);
   found.push([u.id,v.id,p.join(','),diff?'different':'candidate',u.wat,v.wat].join('\t'));
  }
 }
}
writeFileSync(new URL('candidates.tsv',import.meta.url),['shape\told_export\targument_order\tstatus\tnew_shape\told_shape',...found].join('\n')+'\n');
console.log('Cross-shape pairs',found.length,'survived',found.filter(s=>s.includes('candidate')).length,'unique additional shapes',proposed.size);
