import {readFileSync,writeFileSync,openSync,closeSync,readSync,fstatSync} from 'node:fs'
const [w,h,input,output,rate='25']=process.argv.slice(2)
const W=Number(w),H=Number(h),fps=Number(rate),n=W*H
if(![W,H,fps].every(x=>Number.isSafeInteger(x)&&x>0&&x<=65535)||n>64*1024*1024||!output)
  throw Error('Usage: node convert.mjs WIDTH HEIGHT input.rgb output.y4m [integer-fps]')
const fd=openSync(input,'r')
const size=fstatSync(fd).size
if(!size || size%(n*3)) throw Error('Expected one or more complete packed RGB24 frames')
const memory=new WebAssembly.Memory({initial:Math.ceil(6*n/65536)})
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('convert.wasm',import.meta.url)),{env:{memory}})
const src=new Uint8Array(memory.buffer,0,n*3),dst=new Uint8Array(memory.buffer,3*n,n*3)
const target=openSync(output,'wx')
try{
  writeFileSync(target,`YUV4MPEG2 W${W} H${H} F${fps}:1 Ip A1:1 C444 XCOLORRANGE=LIMITED\n`)
  for(let i=0;i<size;i+=src.length){
    for(let offset=0;offset<src.length;){
      const bytes=readSync(fd,src,offset,src.length-offset,null)
      if(!bytes) throw Error('Input ended in a frame')
      offset+=bytes
    }
    if(instance.exports.run(0,3*n,n)!==1) throw Error('Frame refused')
    writeFileSync(target,'FRAME\n')
    writeFileSync(target,dst)
  }
  console.log(`${size/(n*3)} frames · ${W} × ${H} · ${fps} fps · ${output}`)
}finally{ closeSync(target); closeSync(fd) }
