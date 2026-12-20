import fs from 'node:fs'
import {sha,csv,cube,bounds} from './verify.mjs'
const r=+process.argv[2],rows=csv('checks/round'+r+'.csv'),passed=[],files=new Set()
let calls=0
for(const task of new Set(rows.map(x=>x.task))){
 const spec='requests/'+task
 const names=rows.filter(x=>x.task===task&&x.solved==='1').map(x=>'apps/'+x.arm+'-'+task)
 files.add(spec+'.wasm')
 if(names.length) cube(spec,names)
 for(const name of names){
   calls+=bounds(spec,name)
   passed.push(name)
   files.add(name+'.wasm');files.add(name+'.plan.sexp')
 }
}
const receipt='checks/pass'+r+'.txt'
fs.writeFileSync(receipt,passed.join('\n')+'\n')
files.add(receipt)
files.add('checks/round'+r+'.csv')
fs.writeFileSync('checks/pass'+r+'.sha256',[...files].map(f=>sha(f)+'  '+f+'\n').join(''))
console.log({r,verified:passed.length,calls})
