import assert from 'node:assert/strict';
const load=bytes=>new WebAssembly.Module(Buffer.from(bytes,'base64'));
function instantiate({abi,code},id){
  const {f,memory}=new WebAssembly.Instance(load(code[id])).exports;
  return {memory,f:abi[id].reverse?(...args)=>f(...args.reverse()):f};
}
export function compare(corpus,id){
  const {abi,bridges}=corpus;
  const [a,b]=id.split('-'), q=instantiate(corpus,a),wire=instantiate(corpus,b);
  const run=new WebAssembly.Instance(load(bridges[id]),{wire}).exports.run;
  const {params,roots,edges}=abi[a];
  const src=Buffer.from(q.memory.buffer),dst=Buffer.from(wire.memory.buffer);
  return (words=[],fill=0,shift=0)=>{
    src.fill(0);
    const region=Object.values(roots).map(v=>v+shift);
    for(let i=0;i<65536;i+=4)src.writeUInt32LE(fill,i);
    const args=params.map((t,i)=>i in roots?roots[i]+shift:t==='i64'?BigInt(fill)*4294967297n:fill);
    for(const {at,to} of edges){
      src.writeUInt32LE(to+shift,at+shift);region.push(to+shift);
    }
    for(const word of words){
      const [type,i,offset,v]=word.split('/');
      if(type==='ARG'){
        if(params[i]==='i64'){
          const start=BigInt(+offset*32);
          args[i]=(args[i]&~(4294967295n<<start))|(BigInt(v)<<start);
        }else args[i]=+v;
      }else{
        assert.equal(type,'WORD');
        src.writeUInt32LE(+v,(i==='ABSOLUTE'?0:region[i])+(+offset));
      }
    }
    src.copy(dst);
    const x=q.f(...args),y=run(...args);
    const format=v=>[v].flat().map(t=>String(t)).join('/');
    if(format(x)!==format(y))return ['return',format(x),format(y)];
    if(!src.equals(dst)){
      const k=src.findIndex((v,i)=>v!==dst[i]);
      return ['byte@'+k,src[k],dst[k]];
    }
    return null;
  };
}

export function counterexamples(csv){
  return csv.trim().split('\n').slice(1)
 .map(row=>row.split(',')).filter(r=>r[1]==='different')
 .map(([id,,,,raw])=>({id,words:raw?raw.split(' '):[]}));
}
