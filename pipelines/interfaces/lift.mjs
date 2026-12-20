import fs from 'node:fs';
import {fingerprint,bridge} from './interfaces.mjs';
import {obs,host,emit} from './ports.mjs';
export function lift(){
 const prints={},pairs=[],screen=[],extended=[];
 const summarize=(p,v)=>{const result=p.sample(v,-1);return p.outputs.map(i=>result[i])};
 const quick=new Map(),sweeps=new Map();
 for(const [id,o] of Object.entries(obs))if(o.mode==='cells'){
  const p=prints[id]=fingerprint(host('opaque/'+id,id),o);
  if(!p)continue;
  quick.set(id,JSON.stringify([255,65535,2147483647,2147483648,4294967295].map(k=>summarize(p,k))));
  const result=new Uint32Array(65536*p.outputs.length);
  for(let k=0;k<65536;k++){
   const vs=p.sample(k,-1);
   for(let j=0;j<p.outputs.length;j++)result[k*p.outputs.length+j]=vs[p.outputs[j]];
  }
  sweeps.set(id,Buffer.from(result.buffer));
 }

 for(const [a,u] of Object.entries(prints))for(const [b,v] of Object.entries(prints)){
   if(a===b||!u||u.key!==v?.key)continue;
   const name=a+'-'+b;
   emit(name,bridge(obs[a],obs[b],u,v));
   pairs.push([a,b,name]);
   if(quick.get(a)===quick.get(b)){
    screen.push(name);
    if(sweeps.get(a).equals(sweeps.get(b)))extended.push(name);
   }
 }
 fs.writeFileSync('matches.json',JSON.stringify({pairs,screen,extended}));
 fs.writeFileSync('fingerprints.json',JSON.stringify(prints));
 console.log('Candidate pairs, screened, swept',pairs.length,screen.length,extended.length);
}
