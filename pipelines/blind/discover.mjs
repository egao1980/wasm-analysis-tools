import {readFileSync,writeFileSync} from 'node:fs';
const read=n=>readFileSync(new URL(n,import.meta.url));
const lib=new WebAssembly.Instance(new WebAssembly.Module(read('catalog.wasm'))).exports;
const rows=read('catalog.tsv').toString().trim().split('\n').slice(1).map(line=>{
 const [id,types,result,ops,libs,max,wat]=line.split('\t');
 return {id:+id,types:types.split(','),result,ops:+ops,libs:libs.split(","),max:+max,wat,fn:lib['f'+id]};
});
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
const groups=new Map();
for(const k of rows){
 const s=sig(k,k.types.map((_,i)=>i));
 if(s)groups.set(s,[...(groups.get(s)||[]),k]);
}
const found=[];
for(const v of rows){
 for(const p of perms(v.types.map((_,i)=>i))){
  const hits=groups.get(sig(v,p))||[];
  for(const u of hits){
   if(u.id>=v.id||new Set([...u.libs,...v.libs]).size<2||u.types.length!==v.types.length||!v.types.every((t,i)=>t===u.types[p[i]]))continue;
   const diff=more.find(xs=>!Object.is(u.fn(...u.types.map((t,i)=>xs[i][t])),v.fn(...v.types.map((t,i)=>xs[p[i]][t]))));
   const item=[u.id,v.id,p.join(','),diff?'different':'candidate',u.wat,v.wat].join('\t');
   found.push(item);
  }
 }
}
const path=new URL('candidates.tsv',import.meta.url);
writeFileSync(path,['first_id\tsecond_id\targument_order\tstatus\tfirst_expression\tsecond_expression',...found].join('\n')+'\n');
console.log('Cross-shape probes',found.length,'survived',found.filter(s=>s.includes('candidate')).length);
