import {test} from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {materialize,replay} from './study.mjs';
import {bridge,probe,fingerprint} from './interfaces.mjs';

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
