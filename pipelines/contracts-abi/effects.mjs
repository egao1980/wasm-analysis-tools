import fs from 'node:fs';
import {read,instantiate,p,init,train,hold,trace,infer,residual,alias,meta} from './runtime.mjs';
const equations=[],effects=['group,opaque,role,read_factor,write_factor,early_factor,max_read,max_write,max_early,under_read,under_write,under_early,over_read,over_write,over_early,exact_all,role_train,role_held'];
const summary=['group,opaque,tag,formula,formula_pass,predicted_envelope_ok,all_extents_exact,roles_match,gate_errors,bound_tests,bound_errors,alias_train_bad,alias_held_bad,alias_traps'];
function role([r,w,e]){return !w?(r?'read':'unused'):e?'read-write':r?'write-readback':'write'}
for(const row of read('adapters')){
 if(row.group==='training')continue;
 const tag=row.transfer==='-'?row.adapter:row.transfer;
 const info=meta.get(row.opaque),call=instantiate(row,tag);
 const fit=trace(call,train),test=trace(call,hold),m=infer(fit);
 const ok=m&&test.every(t=>t.samples.every(sample=>residual(m,sample)===m[3]));
 const factors=fit[0].stats.map((_,i)=>Math.max(...fit.map(t=>Math.ceil(t.stats[i]/t.n))));
 const max=test[0].stats.map((_,i)=>Math.max(...test.map(t=>t.stats[i])));
 const under=factors.map((f,i)=>test.filter(t=>t.stats[i]>t.n*f).length);
 const over=factors.map((f,i)=>test.filter(t=>t.stats[i]<t.n*f).length);
 let same=true;
 for(let k=0;k<9;k+=3){
  const s=xs=>xs.slice(k,k+3),a=role(s(factors)),b=role(s(max));if(a!==b)same=false;
  effects.push([row.group,row.opaque,['source','primary','sink'][k/3],...s(factors),...s(max),...s(under),...s(over),Number(!(sum(s(under))+sum(s(over)))),a,b].join(','));
 }
 const raw=instantiate(row,tag,false),lo=+info.min,hi=+info.max;
 let gateErrors=0,tests=0,bad=0;
 for(const n of [lo,lo+1,hi-1,hi,hi+1,hi+2])if(Boolean(raw(p,n,hold[0].buf))!==(lo<=n&&n<=hi))gateErrors++;
 const limits=info.limits4.split('/').map(Number);
 for(const n of [lo,lo+1,hi-1,hi])for(let j=0;j<3;j++){
  const [l,h]=limits.slice(j*2,j*2+2);
  for(const val of [l-1,l,l+1,h-1,h,h+1]){
   const points=[...p];points[j]=val;tests++;
   if(Boolean(raw(points,n,hold[1].buf))!==(l<=val&&val<=h))bad++;
  }
 }
 const [unsafe]=alias(raw,train),[unsafe2,trap]=alias(raw,hold);
 summary.push([row.group,row.opaque,tag,m?.join('/')||'-',Number(!!ok),Number(!sum(under)),Number(!(sum(under)+sum(over))),Number(same),gateErrors,tests,bad,unsafe,unsafe2,trap].join(','));
}
function sum(xs){return xs.reduce((a,b)=>a+b,0)}
fs.writeFileSync('effects.csv',effects.join('\n')+'\n');
fs.writeFileSync('conditions.csv',summary.join('\n')+'\n');
for(const group of ['bank','stress']){
 const rows=read('conditions').filter(r=>r.group===group);
 const totals={};
 for(const key of Object.keys(rows[0]).slice(4))totals[key]=sum(rows.map(r=>+r[key]));
 const count=f=>rows.filter(f).length;
 console.log(group,totals,{formula:[...new Set(rows.map(r=>r.formula))].slice(0,8),trainAlias:count(r=>+r.alias_train_bad),testAlias:count(r=>+r.alias_held_bad),missedAlias:count(r=>!+r.alias_train_bad&&+r.alias_held_bad)});
}
