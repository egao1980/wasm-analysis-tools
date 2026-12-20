import {probe} from './interfaces.mjs';
import fs from 'node:fs';
const list=s=>s?s.split('/'):[];
const rows=fs.readFileSync('public.csv','utf8').trim().split('\n').slice(1);
let total=0;
const contracts=['group,opaque,pointer,min,max'],samples=['group,opaque,n,offset,width,expression,i'];
const observations={},permutations=['opaque,flip'];
for(const [i,row] of rows.entries()){
 const [id,p,r]=row.split(','),params=list(p),results=list(r);
 const flip=!!(i%2&&params.length===2&&params[0]===params[1]);
 permutations.push([id,+flip].join(','));
 const obs=probe(fs.readFileSync('metered/'+id+'.wasm'),{params,results,reverse:flip});
 total+=obs.calls;
 if(obs.series){
  contracts.push(['test',id,obs.base,obs.lo,obs.hi].join(','));
  obs.series.forEach(({ops},j)=>ops.forEach(o=>samples.push(['test',id,j+4,...o].join(','))));
  obs.ports=obs.series.map(s=>s.ports);delete obs.series;
 }
 observations[id]=obs;
}
for(const [f,data] of Object.entries({contracts,samples,'scoring/permutations':permutations}))
 fs.writeFileSync(f+'.csv',data.join('\n')+'\n');
fs.writeFileSync('observations.json',JSON.stringify(observations,null,1)+'\n');
console.log({total,counts:Object.values(observations).reduce((a,v)=>(a[v.mode]=(a[v.mode]||0)+1,a),{})});
