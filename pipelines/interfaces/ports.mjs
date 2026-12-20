export {values,port,lit,get,signature,wrap} from './interfaces.mjs';
import fs from 'node:fs';
export const obs=JSON.parse(fs.readFileSync('observations.json'));
export const seq=n=>Array.from({length:n},(_,i)=>i);
export const read=f=>{
 const [header,...rows]=fs.readFileSync(f+'.csv','utf8').trim().split('\n');
 return rows.map(s=>Object.fromEntries(s.split(',').map((v,i)=>[header.split(',')[i],v])));
};
const flips=Object.fromEntries(read('scoring/permutations').map(r=>[r.opaque,+r.flip]));
export const moduleAt=f=>new WebAssembly.Module(fs.readFileSync(f+'.wasm'));
export function host(file,id){
 const e=new WebAssembly.Instance(moduleAt(file)).exports;
 return {memory:e.memory,f:flips[id]?((...args)=>e.f(...args.reverse())):e.f};
}
export const emit=(id,s)=>fs.writeFileSync('compiled/'+id+'.wat',s+'\n');
