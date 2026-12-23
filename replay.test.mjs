import {test} from 'node:test';
import {execFileSync,spawnSync} from 'node:child_process';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';

const cwd=fileURLToPath(new URL('.',import.meta.url));
const node=(args,env=process.env)=>execFileSync(process.execPath,args,{cwd,env,encoding:'utf8'});
function capture(root,id,bytes,driver){
  const dir=path.join(root,id);
  fs.mkdirSync(dir);
  node(['--import','./capture.mjs','--input-type=module','-e',
    `const mod=new WebAssembly.Module(Uint8Array.from([${bytes}]));\n${driver}`,id],
    {...process.env,WASM_CAPTURE:dir});
  node(['v8.mjs','prepare',root,id]);
  return JSON.parse(fs.readFileSync(path.join(dir,'cases.json')));
}

function record(root){
  // (func (export "f") (param i32) (result i32) local.get 0)
  const int=capture(root,'int',[
    0,97,115,109,1,0,0,0,1,6,1,96,1,127,1,127,3,2,1,0,7,5,1,1,102,0,0,
    10,6,1,4,0,32,0,11
  ],`const {f}=new WebAssembly.Instance(mod).exports;
     f(1.75); f(); f(-4294967297.75); f(Infinity);`);
  // Grow by zero, drop the old size and store 42 at address zero.
  const grow=capture(root,'grow',[
    0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,5,3,1,0,1,7,9,2,1,102,0,0,
    1,109,2,0,10,16,1,14,0,65,0,64,0,26,65,0,65,42,58,0,0,11
  ],'new WebAssembly.Instance(mod).exports.f();');
  // Return the old private counter, increment it and try to grow one page.
  const prefix=capture(root,'prefix',[
    0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,2,11,1,3,101,110,118,1,109,2,1,1,2,
    3,2,1,0,6,6,1,127,1,65,0,11,7,5,1,1,102,0,0,10,18,1,16,0,35,0,35,0,
    65,1,106,36,0,65,1,64,0,26,11
  ],`const m=new WebAssembly.Memory({initial:1,maximum:2});
     const {f}=new WebAssembly.Instance(mod,{env:{m}}).exports;
     f(); f();`);
  return {int,grow,prefix};
}

test('replay captured numeric calls and memory growth in V8 and Lisp',async t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'wasm-replay-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const {int,grow,prefix}=record(root);
  assert.deepEqual(int.map(r=>r.result[0][0]),['1','0','-1','0']);
  assert.equal(grow[0].bench,'restore');
  const image=Buffer.alloc(65536);
  image[0]=42;
  assert.equal(grow[0].after,createHash('sha256').update(image).digest('hex'));
  assert.deepEqual(prefix[1].prefix,[0]);
  const pages=h=>fs.statSync(path.join(root,'prefix',h)).size/65536;
  assert.deepEqual([prefix[0].before,prefix[0].after,prefix[1].before,prefix[1].after].map(pages),
                   [1,2,2,2]);
  const ids=['int','grow','prefix'];
  await t.test('V8 validates results and memory after repeated restores',()=>{
    const out=node(['v8.mjs','run',root,...ids]).trim().split('\n');
    assert.equal(out.length,7);
    assert.ok(Number(out.find(line=>line.startsWith('grow\t')).split('\t')[5])>1);
  });
  await t.test('Lisp replays the same seven calls',()=>{
    const report=path.join(root,'results.tsv');
    execFileSync('cl-repo',['run','--','sbcl','--no-userinit','--no-sysinit','--script',
      'study.lisp','check',root,report,...ids],{cwd});
    assert.equal(fs.readFileSync(report,'utf8').trim().split('\n').length,7);
  });
  await t.test('a matching target cannot mask a bad prefix',()=>{
    // Row 1 returns 1 only after row 0. Replaying row 1 alone as the
    // prefix returns 0, yet leaves the counter at 1 for the target.
    const bad={...prefix[1],prefix:[1]};
    fs.writeFileSync(path.join(root,'prefix','cases.json'),JSON.stringify([...prefix,bad]));
    const result=spawnSync(process.execPath,['v8.mjs','run',root,'prefix'],{cwd,encoding:'utf8'});
    assert.equal(result.status,1);
    assert.match(result.stderr,/prefix 2/);
  });
});
