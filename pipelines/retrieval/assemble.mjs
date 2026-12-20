import fs from 'node:fs'
import assert from 'node:assert/strict'
const load=f=>JSON.parse(fs.readFileSync(f+'.json'))
const keys=load('checks/key'),meta=[],rows=[]
function push(q,k,mode,arm,r){
 const {id,d}=keys[q]
 meta.push({id,d,q,k,mode,arm,...r})
 if(r)rows.push('('+k+' "'+id+'" '+r.cost+' '+r.expr+')')
}
const matched=load('blind/matched').queries
for(const q of Object.keys(keys)){
 const a=matched[q].find(x=>x.name==='semantic')
 if(a.expr)assert.ok(fs.readFileSync('frozen/checks/solves.sexp','utf8').includes('31 "'+keys[q].id+'" '+(a.expr.match(/\(/g)||[]).length+' '+a.expr))
 push(q,50,'original','all',a.expr?{expr:a.expr,cost:a.expr.split('(').length-1,kind:'flat search'}:null)
}
for(const [i,mode] of (process.argv.includes('--updated')?['sample','full','updated']:['sample','full']).entries()){
 const data=load('blind/'+mode+'-fit'),plain=load('blind/'+mode+'-plain'),syntax=load('blind/'+mode+'-syntax')
 for(const [q,{d}] of Object.entries(keys)){
   const r=data[q],b=100*(i+1)
   assert.deepEqual(r.raw,plain[q])
   const arms={plain:plain[q],syntax:syntax[q],base:r[0],same:r[1<<d],other:r[31^(1<<d)],all:r[31]}
   Object.entries(arms).forEach(([name,p],j)=>push(q,b+j,mode,name,p))
 }
}
fs.writeFileSync('checks/solves.sexp',rows.join('\n')+'\n')
fs.writeFileSync('checks/entries.json',JSON.stringify(meta))
console.log(rows.length,'candidates')
