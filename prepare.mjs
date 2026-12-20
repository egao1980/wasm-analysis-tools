import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
const {abi,code,bridges}=JSON.parse(fs.readFileSync(process.argv[2]));
const output=path.resolve(process.argv[3]);
fs.mkdirSync(output,{recursive:true});
process.chdir(output);
const name=/^[a-zA-Z0-9_]+$/;
for(const id of Object.keys(code))assert.match(id,name);
for(const pair of Object.keys(bridges)){
 const ids=pair.split('-');
 assert.equal(ids.length,2);
 for(const id of ids)assert.ok(Object.hasOwn(code,id)&&Object.hasOwn(abi,id));
}
fs.mkdirSync('work',{recursive:true});
fs.mkdirSync('work/proofs',{recursive:true});
const ids=Object.keys(bridges);
for(const [id,blob] of Object.entries({...code,...bridges})){
 fs.writeFileSync('work/'+id+'.wasm',Buffer.from(blob,'base64'));
}
const list=xs=>'('+xs.join(' ')+')';
const bool=x=>x?'t':'nil';
const spec=ids.map(id=>{
 const [a,b]=id.split('-'),{roots,edges}=abi[a];
 const bases=Object.values(roots);
 const pointers=Object.keys(roots).map(Number);
 for(const i of pointers)assert.ok(Number.isSafeInteger(i)&&i>=0);
 for(const v of bases)assert.ok(Number.isSafeInteger(v)&&v>=0&&v<=64512);
 const links=edges.map(({at,to})=>{
   assert.ok(Number.isSafeInteger(at)&&Number.isSafeInteger(to)&&to>=0&&to<=64512);
   const i=bases.findIndex(p=>at>=p&&at<p+1024);
   if(i<0)throw Error('Missing origin');
   const out=list([i,at-bases[i],bases.length]);
   bases.push(to);
   return out;
 });
 for(const [i,p] of bases.entries())for(const q of bases.slice(i+1))assert.ok(Math.abs(p-q)>=1024);
 return list([JSON.stringify(a),JSON.stringify(b),bool(abi[a].reverse),bool(abi[b].reverse),list(pointers),list(links)]);
});
fs.writeFileSync('work/jobs.sexp',spec.join('\n')+'\n');
