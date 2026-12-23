import {test} from 'node:test';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {materialize,replay} from './study.mjs';
import {bridge,probe,fingerprint} from './interfaces.mjs';

test('record the exact module range before the driver reuses its buffer', t=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'wasm-capture-'));
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));
  const code=[0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,7,5,1,1,102,0,0,10,6,1,4,0,65,42,11];
  const driver=`
    const code=Uint8Array.from(${JSON.stringify(code)});
    const storage=new Uint8Array(code.length+4);
    storage.set(code,2);
    const mod=new WebAssembly.Module(code.buffer);
    const view=new WebAssembly.Module(new Uint16Array(storage.buffer,2,code.length/2));
    const pending=WebAssembly.instantiate(storage.subarray(2,-2));
    code.fill(0);
    storage.fill(0);
    new WebAssembly.Instance(mod).exports.f();
    new WebAssembly.Instance(view).exports.f();
    (await pending).instance.exports.f();
  `;
  execFileSync(process.execPath,['--import',new URL('./capture.mjs',import.meta.url).href,
    '--input-type=module','-e',driver,'reuse'],{env:{...process.env,WASM_CAPTURE:dir}});
  const rows=fs.readFileSync(path.join(dir,'reuse.jsonl'),'utf8').trim().split('\n').map(JSON.parse);
  assert.equal(rows.length,3);
  for(const row of rows){
    const saved=fs.readFileSync(path.join(dir,row.module));
    assert.deepEqual(saved,Buffer.from(code));
    assert.equal(new WebAssembly.Instance(new WebAssembly.Module(saved)).exports.f(),42);
  }
});

test('probe and align an integer function, reject a mismatched adapter',()=>{
 const example=JSON.parse(fs.readFileSync(new URL('example.json',import.meta.url)));
 const b=Buffer.from(example.code.original,'base64');
 const o=probe(b,{params:['i32'],results:['i32']});
 assert.equal(o.mode,'cells');
 assert.deepEqual(o.inputs,[{arg:0}]);
 const p=fingerprint(new WebAssembly.Instance(new WebAssembly.Module(b)).exports,o);
 assert.deepEqual(p.sample(3,-1),[10]);
 assert.match(bridge(o,o,p,p),/call \$f/);
 assert.throws(()=>bridge(o,o,p,{...p,key:'unrelated'}),/matching fingerprint/);
});

test('only fresh results count, input and output bytes are checked',t=>{
 const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'wasm-study-'));
 t.after(()=>fs.rmSync(tmp,{recursive:true,force:true}));
 const m=path.join(tmp,'study.json'), run=name=>replay(m,path.join(tmp,name));
 const hash=createHash('sha256').update('42').digest('hex');
 const spec={version:1,id:'copy',directories:[],files:{input:['data',hash]},
  steps:[[process.execPath,'-e',"require('node:fs').copyFileSync('input','output')"]],
  expected:{output:hash}};
 const save=()=>fs.writeFileSync(m,JSON.stringify(spec));
 fs.writeFileSync(path.join(tmp,'data'),'42');
 save();
 run('ok');
 assert.throws(()=>run('ok'),/empty/);
 spec.expected.output='bad';save();
 assert.throws(()=>run('wrong'),/differs/);
 spec.files.output=spec.files.input;save();
 assert.throws(()=>run('loaded'),/preloaded/);
 spec.files={input:['data','bad']};save();
 assert.throws(()=>run('changed'),/source differs/);
 spec.files={'../escape':['data',hash]};save();
 assert.throws(()=>materialize(m,path.join(tmp,'escape-test')),/Outside root/);
});
