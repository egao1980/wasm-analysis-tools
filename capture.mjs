// V8 reference recorder for trusted, sequential study drivers only.
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {isAnyArrayBuffer} from 'node:util/types';

const dir=process.env.WASM_CAPTURE;
if(dir && process.argv[1]) record(dir,path.basename(process.argv[1]));

function record(dir,driver){
  const W=WebAssembly, {Module,Instance,instantiate}=W, bytes=new WeakMap();
  const quota=8, limit=4;
  let count=0, calls=0;
  function save(data){
    const key=createHash('sha256').update(data).digest('hex');
    if(!fs.existsSync(path.join(dir,key)))fs.writeFileSync(path.join(dir,key),data);
    return key;
  }
  const literal=x=>Object.is(x,-0)?'-0':String(x)+(typeof x==='bigint'?'n':'');
  const log=path.join(dir,driver+'.jsonl');
  if(fs.existsSync(log))return;
  function observe(instance,mod,imports){
    const raw=bytes.get(mod);
    if(!raw||count>=quota)return instance;
    const links=Module.imports(mod);
    if(links.length>1||links.some(x=>x.kind!=='memory'))return instance;
    const [link]=links, exp=instance.exports;
    const names=Object.keys(exp).filter(k=>exp[k] instanceof W.Memory);
    if(names.length>1)return instance;
    const mem=link?imports[link.module][link.name]:exp[names[0]];
    if(mem && mem.buffer.byteLength>2097152)return instance;
    const snapshot=()=>mem?save(Buffer.from(mem.buffer)):null;
    const out=Object.create(null);
    let used=0, hash;
    ++count;
    for(const [name,fn] of Object.entries(exp)){
      if(typeof fn!=='function'){out[name]=fn;continue}
      const proxy=(...args)=>{
        if(used>=limit||calls>=quota*limit)return fn(...args);
        ++used;++calls;
        const row={driver,module:hash??=save(raw),name,link,memory:names[0],
          args:args.slice(0,fn.length).map(literal),before:snapshot()};
        try{
          const value=fn(...args);
          row.result=(value===undefined?[]:[value].flat()).map(literal);
          return value;
        }catch(e){
          if(e instanceof W.RuntimeError)row.trap=true;
          throw e;
        }finally{
          row.after=snapshot();
          fs.appendFileSync(log,JSON.stringify(row)+'\n');
        }
      };
      Object.defineProperty(proxy,'length',{value:fn.length});
      out[name]=proxy;
    }
    Object.defineProperty(instance,'exports',{value:Object.freeze(out)});
    return instance;
  }
  // Keep a private copy of exactly the bytes V8 reads, even for non-byte views.
  function copySource(data){
    if(ArrayBuffer.isView(data))return Buffer.from(new Uint8Array(data.buffer,data.byteOffset,data.byteLength));
    if(isAnyArrayBuffer(data))return Buffer.from(new Uint8Array(data));
  }
  W.Module=class extends Module{
    constructor(data,...rest){
      const raw=copySource(data);
      super(data,...rest);
      bytes.set(this,raw);
    }
  };
  W.Instance=class extends Instance{
    constructor(mod,imports){super(mod,imports);observe(this,mod,imports)}
  };
  W.instantiate=async function(data,imports,...rest){
    const raw=copySource(data);
    const res=await instantiate(data,imports,...rest);
    if(data instanceof Module)return observe(res,data,imports);
    bytes.set(res.module,raw);observe(res.instance,res.module,imports);
    return res;
  };
}
