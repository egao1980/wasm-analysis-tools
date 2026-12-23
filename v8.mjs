// Reference implementation. Snapshot replay needs no Node preload.
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {isDeepStrictEqual} from "node:util";
import assert from 'node:assert/strict';

const [mode,root,...ids]=process.argv.slice(2);
assert.ok(['prepare','run'].includes(mode)&&ids.length);
const hash=data=>createHash('sha256').update(data).digest('hex');
const value=s=>s.endsWith('n')?BigInt(s.slice(0,-1)):Number(s);
function encode(s){
  const b=Buffer.alloc(8),x=Number(value(s));
  b.writeFloatLE(x);
  const f32=b.readUInt32LE();
  b.writeDoubleLE(x);
  return [s, f32,String(b.readBigUInt64LE())];
}
function outcome(f,args){
  try{
    const v=f(...args);
    return v===undefined?[]:[v].flat();
  }catch(e){
    if(e instanceof WebAssembly.RuntimeError)return 'trap';
    throw e;
  }
}
const now=process.hrtime.bigint;
function measure(call){
  let n=1,sink;
  function batch(){
    const start=now();
    for(let i=0;i<n;++i)sink=call();
    return Number(now()-start);
  }
  while(batch()<5000000&&n<1048576)n*=2;
  const runs=Array.from({length:5},()=>batch()/n).sort((a,b)=>a-b);
  return [n,runs[2],sink];
}
for(const id of ids){
  const dir=path.join(root,id),file=path.join(dir,'cases.json');
  let rows;
  if(mode==='prepare'){
    rows=[];
    for(const f of fs.readdirSync(dir).filter(x=>x.endsWith('.jsonl')).sort()){
      for(const line of fs.readFileSync(path.join(dir,f),'utf8').trim().split('\n')){
        const row=JSON.parse(line);
        row.args=row.args.map(encode);
        if(!row.trap)row.result=row.result.map(encode);
        rows.push(row);
      }
    }
    assert.ok(rows.length,id);
  }else rows=JSON.parse(fs.readFileSync(file));
  const read=h=>{
    const b=fs.readFileSync(path.join(dir,h));
    assert.equal(hash(b),h);
    return b;
  };
  const modules=new Map();
  for(const [i,row] of rows.entries()){
    const {module:m,link,name,before,after,trap,driver}=row;
    if(!modules.has(m))modules.set(m,new WebAssembly.Module(read(m)));
    const data=before&&read(before);
    function attempt(prefix){
      const prior=prefix.map(j=>{
        assert.ok(j>=0&&j<i&&rows[j].module===m);
        return rows[j];
      });
      let shared;
      if(link){
        const chain=[...prior,row];
        const pages=h=>read(h).length/65536;
        const initial=pages(chain[0].before);
        const maximum=Math.max(...chain.flatMap(r=>[pages(r.before),pages(r.after)]));
        shared=new WebAssembly.Memory({initial,maximum});
      }
      const exports=new WebAssembly.Instance(modules.get(m),link?{[link.module]:{[link.name]:shared}}:{}).exports;
      const memory=shared||exports[row.memory];
      function matches(record=row){
        if(record.before){
          const b=read(record.before),delta=b.length/65536-memory.buffer.byteLength/65536;
          if(delta<0)return false;
          if(delta>0)memory.grow(delta);
          new Uint8Array(memory.buffer).set(b);
        }
        const actual=outcome(exports[record.name],record.args.map(a=>value(a[0])));
        const expected=record.trap?'trap':record.result.map(a=>value(a[0]));
        return isDeepStrictEqual(actual,expected)&&
          (!record.after||hash(Buffer.from(memory.buffer))===record.after);
      }
      // A prefix is usable only if every intermediate call replayed exactly.
      if(!prior.every(matches))return {matches:()=>false};
      const f=exports[name],args=row.args.map(a=>value(a[0]));
      const expected=trap?'trap':row.result.map(a=>value(a[0]));
      return {matches,memory,f,args,expected};
    }
    const {matches,memory,f,args,expected}=attempt(row.prefix||[]);
    if(mode==='prepare'){
      if(!matches()){
        for(let start=i-1;start>=Math.max(0,i-3);--start){
          if(rows[start].driver!==driver||rows[start].module!==m)break;
          const prefix=Array.from({length:i-start},(_,k)=>start+k);
          if(attempt(prefix).matches()){row.prefix=prefix;break}
        }
        if(!row.prefix)throw Error('Cannot replay '+id+' case '+i);
      }else if(!trap&&(!data||memory.buffer.byteLength===data.length)){
        if(matches())row.bench=before===after?'invoke':'restore';

      }
      continue;
    }
    assert.ok(matches(),id+' '+i);
    let n=0,ns=0;
    if(row.bench){
      let sink;
      const invoke=()=>f(...args);
      let bytes=memory&&new Uint8Array(memory.buffer);
      function restoreAndInvoke(){
        // Even memory.grow 0 can detach the previous ArrayBuffer.
        if(bytes.buffer!==memory.buffer)bytes=new Uint8Array(memory.buffer);
        bytes.set(data);
        return invoke();
      }
      [n,ns,sink]=measure(row.bench==='restore'?restoreAndInvoke:invoke);
      assert.deepEqual(sink===undefined?[]:[sink].flat(),expected);
      if(after)assert.equal(hash(Buffer.from(memory.buffer)),after);
    }
    console.log([id,i,driver,name,trap?'trap':before!==after?'write':before?'stable':'scalar',n,ns.toFixed(2)].join('\t'));
  }
  if(mode==='prepare')fs.writeFileSync(file,JSON.stringify(rows)+'\n');
}
