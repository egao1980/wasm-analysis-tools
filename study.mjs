// Trusted study plans only. All commands and Lisp transcripts execute locally.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {spawnSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {fileURLToPath,pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';

const root=path.dirname(fileURLToPath(import.meta.url));
const digest=b=>createHash('sha256').update(b).digest('hex');
function under(base,file){
 const p=path.resolve(base,file);
 if(!p.startsWith(path.resolve(base)+path.sep))throw Error('Outside root: '+file);
 return p;
}
export function materialize(manifest,dir){
 const spec=JSON.parse(fs.readFileSync(manifest)),base=path.dirname(manifest);
 if(spec.version!==1)throw Error('Unsupported study format');
 fs.mkdirSync(dir,{recursive:true});
 if(fs.readdirSync(dir).length)throw Error('Output directory must be empty');
 for(const d of spec.directories)fs.mkdirSync(under(dir,d),{recursive:true});
 for(const [dest,[source,sha]] of Object.entries(spec.files)){
  const target=under(dir,dest);
  fs.mkdirSync(path.dirname(target),{recursive:true});
  const input=source.startsWith('@')?under(root,source.slice(1)):under(base,source);
  let data=fs.readFileSync(input);
  if(source.endsWith('.in.md')){
   data=Buffer.from(data.toString().replace(/@@include\(([^)]+)\)@@/g,(_,name)=>
     fs.readFileSync(under(root,name),'utf8').split('\n').slice(1,-1).join('\n')));
  }
  assert.equal(digest(data),sha,dest+' source differs');
  fs.writeFileSync(target,data,{flag:'wx'});
 }
 return spec;
}
const quote=s=>JSON.stringify(s);
function subcommand(args,cwd){
 return '(uiop:run-program (list '+args.map(quote).join(' ')+') :directory (truename '+quote(cwd+'/')+') :output t :error-output t)';
}
// Use a single fresh CL-USER image for a transcript chain. Some generations
// learn from earlier stages in that image and interleave V8 probes.
export function transcript(stages,dir){
 const src=['(require :asdf)','(in-package :cl-user)'];
 for(const {lisp,limit,before=[],after={}} of stages){
  const folder=path.dirname(lisp),file=under(dir,lisp);
  const blocks=Array.from(fs.readFileSync(file,'utf8').matchAll(/^```lisp\n([\s\S]*?)^```\s*$/gm),m=>m[1]);
  assert.ok(blocks.length,'Missing Common Lisp in '+lisp);
  for(const cmd of before)src.push(subcommand(cmd,folder));
  blocks.slice(0,limit).forEach((block,i)=>{
    src.push(block.replace(/(\(defparameter \*(?:out-dir|fx-home|u-home|h-home|example)\* )#p"\.\/"/gi,
       (_,head)=>head+'(truename '+quote(folder+'/')+')'));
    const next=after[i+1];
    if(next)src.push(typeof next==='string'?next:subcommand(next,folder));
  });
 }
 return src.join('\n')+'\n';
}
function registry(){
 const cache=process.env.CL_REPO_SYSTEMS||path.join(os.homedir(),'.local/share/cl-repository/systems');
 const pins=['wasm-protocol/0.18.0','wasm-backend-lisp/0.10.0','logic-protocol/0.8.0','logic-backend-datalog/0.8.0','atomic-protocol/0.2.0','concurrency-protocol/0.2.0','encoding-protocol/0.16.0','babel/0.5.0','alexandria/1.0.1','trivial-features/1.0.1'];
 return pins.map(p=>path.join(cache,p)+'/').filter(p=>fs.existsSync(p)).join(':')+':';
}
export function replay(manifest,dir){
 const spec=materialize(manifest,dir);
 if(!Object.keys(spec.expected).length)throw Error('No outputs to verify');
 for(const file of Object.keys(spec.expected)){
   if(fs.existsSync(under(dir,file)))throw Error('Output preloaded: '+file);
 }
 for(const step of spec.steps){
   const env={...process.env};
   const args=step.transcripts?['sbcl','--dynamic-space-size',process.env.WASM_HEAP_MB||'4096','--no-userinit','--no-sysinit','--script','/dev/stdin']:step;
   if(step.transcripts){
     env.CL_SOURCE_REGISTRY ||= registry();
     env.XDG_CACHE_HOME=process.env.MAP_CACHE||path.resolve(dir,'.cache');
   }
   const r=spawnSync(args[0],args.slice(1),{cwd:dir,env,stdio:['pipe','inherit','inherit'],
      input:step.transcripts?transcript(step.transcripts,dir):undefined});
   if(r.error)throw r.error;
   if(r.status!==0)throw Error(args.join(' ')+' failed '+(r.signal||r.status));
 }
 const mismatches=[];
 for(const [file,hash] of Object.entries(spec.expected)){
   const f=under(dir,file);
   if(!fs.existsSync(f)||digest(fs.readFileSync(f))!==hash)mismatches.push(file);
 }
 if(mismatches.length)throw Error(spec.id+' differs: '+mismatches.join(', '));
 console.log('PASS',spec.id,Object.keys(spec.expected).length,'regenerated files match');
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url){
 const [file,output,option]=process.argv.slice(2);
 if(!file||!output||option&&option!=='--prepare')throw Error('Usage: node study.mjs manifest.json EMPTY_DIRECTORY [--prepare]');
 (option?materialize:replay)(path.resolve(file),path.resolve(output));
}
