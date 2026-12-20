import fs from 'node:fs'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {tasks} from './challenge/tasks.mjs'
const round=process.argv[2]
const read=p=>fs.readFileSync(p)
const hash=f=>createHash('sha256').update(read(f)).digest('hex')
const lines=read('checks/round'+round+'.csv').toString().trimEnd().split('\n').slice(1)
const passed=[],artifacts=[],refs=new Map(),report=[],rejected=[]
const keys=JSON.parse(read('checks/key.json')),extra=Object.fromEntries(Object.keys(keys).map(q=>[q,[]]))
let scans=0
const base=new Uint8Array(6*65536)
for(let p=0;p<65536;p++){base[p*2]=p>>>8;base[p*2+1]=p&255}
for(const line of lines){
 const [m,id,raw,cost,size,tags]=line.split(',')
 const path='apps/'+(round==='probe'?'p':'m')+m.padStart(2,'0')+'-'+id
 const t=tasks.find(x=>x.id===id)
 assert.equal(t.split,['4','probe','audit','control'].includes(round)?'test':'train')
 if(!refs.has(id)){
   const expected=base.slice(),dv=new DataView(expected.buffer)
   for(let p=0;p<65536;p++)dv.setInt32(131072+p*4,t.oracle(p>>>8,p&255),true)
   refs.set(id,expected)
 }
 const labels=tags?tags.split('|'):[], counts=labels.map(()=>0)
 const memory=new WebAssembly.Memory({initial:6}),a=new Uint8Array(memory.buffer)
 function instance(suffix){
   const f=path+suffix+'.wasm'
   artifacts.push(f)
   return new WebAssembly.Instance(new WebAssembly.Module(read(f)),{env:{memory},trace:{hit:i=>{counts[i]++}}}).exports
 }
 const app=instance(''),trace=instance('-trace')
 let bad=0,first
 for(let p=0;p<65536;p++){
   const x=p>>>8,y=p&255,want=t.oracle(x,y),got=app.apply(x,y)
   if(want!==got){bad++;first??={x,y,want,got}}
 }
 if(bad){
   const q=Object.keys(keys).find(q=>keys[q].id===id)
   const points=new Map(JSON.parse(read('blind/'+q+'.json')))
   for(const [p,v] of points)assert.equal(app.apply(p>>>8,p&255),v)
   if(+m===105){
     const diff=first.y-first.x
     for(let x=0;x<=255;x++){
       const y=x+diff
       if(y>=0&&y<256&&!points.has(x*256+y))extra[q].push([x*256+y,t.oracle(x,y)])
     }
   }
   rejected.push({path,bad,first})
   continue
 }
 for(const impl of [app,trace]){
   a.set(base);a.fill(91,131072)
   assert.equal(impl.run(0,131072,65536),1)
   assert.equal(Buffer.compare(a,refs.get(id)),0,path)
 }
 assert.ok(labels.every((x,i)=>x==='-'?counts[i]===0:counts[i]>0))
 const all=counts.reduce((n,x)=>n+x,0)
 report.push([path,all,labels.map((x,i)=>x+'='+counts[i]).join('|')].join(','))
 for(const [src,dst,n] of [[0,0,0],[a.length,a.length,0],[a.length+1,0,0],[0,1,1],[2,0,1],[4,0,1],[7,9,1],[5,37,16],[5,36,16],[0,a.length-4,1],[0,a.length-3,1],[a.length-2,0,1],[a.length-1,0,1],[0,0,0x40000001],[0xffffffff,1,2],[0,0xffffffff,1],[100,2,23],[98,3,24]]){
    const want=a.slice(), L=a.length,yes=src+2*n<=L&&dst+4*n<=L&&(src+2*n<=dst||dst+4*n<=src)
    if(yes){
      const dv=new DataView(want.buffer)
      for(let p=0;p<n;p++)dv.setInt32(dst+4*p,t.oracle(a[src+p*2],a[src+p*2+1]),true)
    }
    assert.equal(app.run(src,dst,n),+yes)
    assert.equal(Buffer.compare(a,want),0)
    scans++
 }
 passed.push(path)
}
const receipt='checks/verified'+round+'.txt'
fs.writeFileSync(receipt,passed.join('\n')+'\n')
fs.writeFileSync('checks/counts'+round+'.csv',['app,calls,trace',...report].join('\n')+'\n')
fs.writeFileSync('checks/gate'+round+'.sha256',[receipt,...artifacts].map(f=>hash(f)+'  '+f+'\n').join(''))
fs.writeFileSync('checks/rejected.json',JSON.stringify(rejected,null,2)+'\n')
if(process.argv.includes('--feedback'))fs.writeFileSync('blind/extra.json',JSON.stringify(extra))
else assert.deepEqual(JSON.parse(read('blind/extra.json')),extra)
console.log({round,passed:passed.length,scans,rejected,extra:Object.values(extra).flat().length})
