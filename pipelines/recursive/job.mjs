import fs from 'node:fs'
import assert from 'node:assert/strict'
import {load,buf,sha} from './verify.mjs'
const depth=Number(process.argv[2])
const stem='apps/job'+depth,ref='requests/job'+depth
const spec=load(ref), live=new WebAssembly.Memory({initial:16}), traced=new WebAssembly.Memory({initial:16})
const app=load(stem,live),calls={}
function wire(path){
  let instance
  if(!path.startsWith('apps/job'))instance=load(path,traced)
  else {
    const [self,left,right]=fs.readFileSync(path+'.tsv','utf8').trim().split('\t')
    assert.equal(self,path)
    instance=load(path+'-calls',traced,{left:wire(left),right:wire(right)})
  }
  return {run(...args){calls[path]=(calls[path]||0)+1;return instance.run(...args)}}
}
const proxy=wire(stem)
const n=65536,tot=buf(live).length,dst=3*n
const [R,W,S]=spec.effects(n)
assert.deepEqual([R,W,S],[3*n,n,depth*(3*n+3)])
for(let r=0;r<256;r++){
 const a=buf(live),b=buf(traced)
 a.fill(165)
 for(let i=0;i<n;i++){a[3*i]=r;a[3*i+1]=i>>>8;a[3*i+2]=i&255}
 b.set(a)
 const src=Buffer.from(a.subarray(0,dst))
 assert.equal(app.run(0,dst,n),1)
 assert.equal(proxy.run(0,dst,n),1)
 assert.equal(a.compare(b),0)
 assert.equal(a.subarray(0,dst).compare(src),0)
 assert.ok(a.subarray(dst+W+S).every(x=>x===165))
 for(let i=0;i<n;i++)if(a[dst+i]!==spec.pixel(r,i>>>8,i&255))throw Error('wrong output '+[r,i])
}
assert.equal(Object.keys(calls).length>=3,true)
assert.equal(Object.entries(calls).filter(([k])=>!k.startsWith('apps/job')).reduce((s,[k,v])=>s+v,0),256*(depth+1))
let cases=0
for(const n of [0,1,2,3,31,113,311,1000,0xffffffff,0x55555555]){
 const r=3*n,w=n+(n?depth*(3*n+3):0)
 for(const pair of [[0,r],[0,tot-w],[w,0],[1,1],[2,2+r],[w-1,0],[tot-r,0],[0,tot-w+1],[tot,tot],[-1,0]]){
  const [s,d]=pair.map(x=>x>>>0),a=buf(live)
  const before=Buffer.from(a)
  const ok=s+r<=tot&&d+w<=tot&&(s+r<=d||d+w<=s)
  assert.equal(app.run(s,d,n),+ok)
  if(ok){
    for(let i=0;i<n;i++){
      const p=s+3*i
      assert.equal(a[d+i],spec.pixel(before[p],before[p+1],before[p+2]))
    }
    assert.equal(a.subarray(0,d).compare(before.subarray(0,d)),0)
    assert.equal(a.subarray(d+w).compare(before.subarray(d+w)),0)
  }else assert.equal(a.compare(before),0)
  cases++
 }
}
const receipt='checks/job'+depth+'.txt'
fs.writeFileSync(receipt,stem+'\n'+JSON.stringify({cases,calls,pixels:256*n})+'\n')
fs.writeFileSync('checks/job'+depth+'.sha256',[stem+'.wasm',stem+'-calls.wasm',stem+'.tsv',ref+'.wasm',receipt].map(p=>sha(p)+'  '+p+'\n').join(''))
console.log({depth,cases,calls})
