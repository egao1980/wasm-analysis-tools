import fs from 'node:fs'
const lines=f=>fs.readFileSync('frozen/'+f,'utf8').trim().split('\n')
const order=lines('checks/observations.txt').map(s=>s.split(' '))
let seed=93441
for(let i=order.length-1;i>0;i--){
 const j=(seed=Math.imul(seed,16807)>>>0)%(i+1)
 ;[order[i],order[j]]=[order[j],order[i]]
}
const anchors=[0,1,2,4,8,16,32,64,128,255]
const indices=new Set([0,65535,255,65280,0x55aa,0xaa55,0x10f0,0xf010])
for(let i=0;i<1024;i++)indices.add((i*42917+1013)&65535)
for(let u=0;u<256;u++){
 for(let a of anchors){indices.add(u*256+a);indices.add(256*a+u)}
 for(let d=-2;d<=2;d++)indices.add(u*256+((u+d)&255))
}
const map={}
for(const [i,[id,d]] of order.entries()){
 const q='q'+i
 map[q]={id,d:+d}
 const b=fs.readFileSync('frozen/checks/'+id+'.bin')
 fs.writeFileSync('blind/'+q+'.bin',b)
 fs.writeFileSync('blind/'+q+'.json',JSON.stringify([...indices].map(p=>[p,b.readInt32LE(p*4)])))
}
fs.writeFileSync('checks/key.json',JSON.stringify(map))
fs.writeFileSync('blind/set.json',JSON.stringify({queries:Object.keys(map),anchors,n:indices.size}))
fs.copyFileSync('frozen/bank/blind.wasm','blind/lib.wasm')
fs.writeFileSync('blind/lib.csv',lines('bank/blind.csv').map(s=>s.replace(/,[^,]+,/,',,')).join('\n')+'\n')
console.log(indices.size,'training points per query')
