import fs from 'node:fs';
import {read,instantiate,p,init,train,hold,trace,infer,residual,alias} from './runtime.mjs';
function fresh(n,mode,s){
 const b=init(n,0,s+mode*836);
 for(let j=0;j<512;j++){
  if(mode===1)b[p[0]+j]=j%2?255:0;
  if(mode===2)b[p[0]+j]=j<3?0:(b[p[0]+j]|1);
  if(mode===3)b[p[0]+j]=[57,49,0,13,32,10,255,48,50][j%9];
  if(mode===4)b[p[0]+j]=j===1?1:255;
 }
 return {n,buf:b};
}
const extraTrain=[0,2,3,13,19,25,38,50].flatMap(n=>[0,1,2,3,4].map(k=>fresh(n,k,321)));
const single=Array.from({length:256},(_,k)=>{const a=fresh(1,0,522);a.buf[p[0]]=k;return a});
const extraTest=[0,1,2,3,12,14,18,20,24,29,33,39,44,49,55,58,62,63,64].flatMap(n=>
 [0,1,2,3,4,5].map(k=>fresh(n,k,6943)));
function envelope(traces,i){
 const maxima=new Map();
 for(const row of traces)maxima.set(row.n,Math.max(maxima.get(row.n)||0,row.stats[i]));
 const entries=[...maxima.entries()].filter(([n])=>n>0),f=entries.find(([n])=>n===1)[1];
 let best=null;
 for(let k=0;k<=Math.max(...entries.map(([n,v])=>Math.ceil(v/n)));k++){
  const b=Math.max(...entries.filter(([n,v])=>v>f).map(([n,v])=>v-k*n),-k);
  const score=entries.reduce((a,[n,v])=>a+Math.max(f,b+k*n)-v,0);
  if(!best||best.score>score)best={score,f,k,b,z:maxima.get(0)};
 }
 return best;
}
const runBound=(m,n)=>n?Math.max(m.f,m.k*n+m.b):m.z;
const sweep=Array.from({length:256},(_,k)=>{const a=fresh(64,0,k+21001);a.buf.fill(k,p[0],p[0]+512);return a});
const finalTest=Array.from({length:65},(_,n)=>[0,1,2].map(k=>{
 const a=fresh(n,0,21719+k);
 for(let j=0;j<512;j++){
  if(k===1)a.buf[p[0]+j]=32+a.buf[p[0]+j]%94;
  if(k===2)a.buf[p[0]+j]=j===n-1?255:48+a.buf[p[0]+j]%10;
 }
 return a;
})).flat();
const full=['group,opaque,prior_under,sweep_under,sweep_exact,conservative_under,conservative_exact,alias_changed,alias_missed,alias_conservative,formula_pass'];
const footprints=['group,opaque,role,operation,zero_length,floor,factor,offset,under_calls,over_calls,max_under,max_over'];
const follow=['group,opaque,base_under,revised_under,exact,alias_warning,alias_changed,alias_missed,alias_conservative,output_pass'];
const detail=['group,opaque,role,operation,zero_length,floor,factor,offset,under_calls,over_calls,max_under,max_over'];
for(const row of read('adapters')){
 if(row.group==='training')continue;
 const tag=row.transfer==='-'?row.adapter:row.transfer;
 const call=instantiate(row,tag),raw=instantiate(row,tag,false);
 const base=trace(call,train),dev=base.concat(trace(call,extraTrain),trace(call,single)),test=trace(call,extraTest);
 const old=base[0].stats.map((_,i)=>Math.max(...base.map(t=>Math.ceil(t.stats[i]/t.n))));
 const eq=infer(base),output=!!eq&&test.every(t=>t.samples.every(s=>residual(eq,s)===eq[3]));
 let under=false,over=false,bad=false;
 for(let i=0;i<9;i++){
  const m=envelope(dev,i),delta=test.map(t=>runBound(m,t.n)-t.stats[i]);
  if(test.some(t=>t.n*old[i]<t.stats[i]))bad=true;
  if(delta.some(d=>d<0))under=true;
  if(delta.some(d=>d>0))over=true;
  detail.push([row.group,row.opaque,['source','primary','sink'][Math.floor(i/3)],['read','write','read-before-write'][i%3],
    m.z,m.f,m.k,m.b,delta.filter(d=>d<0).length,delta.filter(d=>d>0).length,Math.max(0,-Math.min(...delta)),Math.max(0,...delta)].join(','));
 }
 const alert=alias(raw,train.concat(extraTrain,single))[0]>0,observed=alias(raw,extraTest)[0]>0;
 follow.push([row.group,row.opaque,+bad,+under,+(!under&&!over),+alert,+observed,+(!alert&&observed),+(alert&&!observed),+output].join(','));
 const revised=dev.concat(trace(call,sweep)),freshTests=trace(call,finalTest);
 let wrong=0,large=0,prior=0,guard=0,slack=0;
 for(let i=0;i<9;i++){
  const a=envelope(dev,i),m=envelope(revised,i),delta=freshTests.map(t=>runBound(m,t.n)-t.stats[i]);
  if(freshTests.some(t=>runBound(a,t.n)<t.stats[i]))prior++;
  if(delta.some(d=>d<0))wrong++;
  if(delta.some(d=>d>0))large++;
  const gd=freshTests.map(t=>Math.max(runBound(m,t.n),t.n*old[i])-t.stats[i]);
  if(gd.some(d=>d<0))guard++;
  if(gd.some(d=>d>0))slack++;
  footprints.push([row.group,row.opaque,['source','primary','sink'][Math.floor(i/3)],['read','write','read-before-write'][i%3],
    m.z,m.f,m.k,m.b,delta.filter(d=>d<0).length,delta.filter(d=>d>0).length,Math.max(0,-Math.min(...delta)),Math.max(0,...delta)].join(','));
 }
 const failed=alias(raw,finalTest)[0]>0;
 full.push([row.group,row.opaque,+!!prior,+!!wrong,+(!wrong&&!large),+!!guard,+(!guard&&!slack),+failed,+(!alert&&failed),+(alert&&!failed),+(!!eq&&freshTests.every(t=>t.samples.every(s=>residual(eq,s)===eq[3])))].join(','));
}
fs.writeFileSync('envelopes.csv',detail.join('\n')+'\n');
fs.writeFileSync('followup.csv',follow.join('\n')+'\n');
for(const g of ['bank','stress']){
 const rows=read('followup').filter(r=>r.group===g);
 console.log(g,Object.fromEntries(Object.keys(rows[0]).slice(2).map(k=>[k,rows.reduce((a,r)=>a+Number(r[k]),0)])));
}
fs.writeFileSync('final-effects.csv',footprints.join('\n')+'\n');
fs.writeFileSync('sweep.csv',full.join('\n')+'\n');
for(const g of ['bank','stress']){
 const rows=read('sweep').filter(r=>r.group===g);
 console.log(g,Object.fromEntries(Object.keys(rows[0]).slice(2).map(k=>[k,rows.reduce((a,r)=>a+Number(r[k]),0)])));
}
