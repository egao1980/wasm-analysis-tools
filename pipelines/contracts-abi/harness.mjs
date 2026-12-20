// Sealed call boundary. Only the test harness sees the permutation.
import fs from 'node:fs';
export function harness(dir,id,reverse){
 const exp=new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(dir+'/'+id+'.wasm'))).exports;
 const memory=Buffer.from(exp.memory.buffer),events=new Int32Array(exp.memory.buffer,73728,12289);
 let calls=0;
 const invoke=(args,wire,base,init)=>{
   calls++;memory.fill(193,0,65536);events[0]=0;
   if(init)init.copy(memory,0);
   if(wire)wire.copy(memory,base);
   let ok=true,result;
   try{result=exp.f(args[+reverse],args[1-(+reverse)])}
   catch(e){if(!(e instanceof WebAssembly.RuntimeError))throw e;ok=false}
   const accesses=[];
   if(events[0]>=12288)throw Error("meter capacity");
   for(let k=0;k<events[0];k++)accesses.push([(events[k+1]&65535),(events[k+1]>>16)]);
   return {ok,result,accesses,bytes:memory};
 };
 return {invoke,calls:()=>calls};
}
export const ids=group=>fs.readdirSync(group).filter(f=>f.endsWith('.wasm')).sort().map(f=>f.slice(0,-5));
