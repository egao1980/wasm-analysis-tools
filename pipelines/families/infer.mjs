// Infer linear access and state recurrences from stack-wasm's normalized, typed TSV.
import fs from 'node:fs'
const strict=process.argv.includes('--strict'),prefix=strict?'strict-':''
const names=['resize','photon','A','B','C','D','E',...Array.from({length:12},(_,i)=>'s'+String(i+1).padStart(2,'0'))]
const all=names.flatMap((name,at)=>fs.readFileSync('baseline/pool/'+name+'.tsv','utf8').trim().split('\n').slice(1).map(line=>{
 const [id,fn,t,w,r,ops,body]=line.split('\t')
 return {id,at,t:t.split(','),w:w?w.split(',').map(Number):[],r:r?r.split(','):[],ops:ops.split(','),body}
}))
const no=Symbol(),check=b=>{if(!b)throw no}
const equal=(a,b)=>JSON.stringify(a)===JSON.stringify(b)
const plus=(a,b,sign=1)=>{check(Array.isArray(a)&&Array.isArray(b));return a.map((x,i)=>x+b[i]*sign)}
const sub=(a,b)=>plus(a,b,-1), scale=(a,z)=>(check(Array.isArray(a)),a.map(x=>x*z))
const constant=a=>a.slice(1).every(x=>x===0)
const width=op=>+(op.match(/(?:store|load)(8|16|32)/)?.[1]||op.substring(1,3))/8
function infer(f){
 const {body,t,w,r}=f
 check(t.every(x=>x==='i32'||x==='i64')&&r.length===w.length)
 check(body.startsWith('(loop ')&&body.endsWith(' end)')&&!body.includes('offset='))
 const tokens=body.slice(6,-5).split(' ').filter(x=>!x.startsWith('align='))
 const v=(c=0,j=-1)=>[c,...t.map((_,i)=>+(i===j))]
 const base=t.map((_,i)=>v(0,i)),env=base.slice(),s=[],stores=[]
 let test,pre=false,loaded=0
 function condition(){
 const top=s.pop()
 check(!s.length&&top)
 return top.op?top:{op:'ne',a:top,b:v(),type:'i32'}
 }
 for(let i=0;i<tokens.length;i++){
 const op=tokens[i],type=op.slice(0,3)
 if(op==='local.get'){s.push(env[+tokens[++i]])}
 else if(op==='local.tee'||op==='local.set'){const j=+tokens[++i];check(Array.isArray(s.at(-1)));env[j]=s.at(-1);if(op==='local.set')s.pop()}
 else if(op.endsWith('.const')){const c=Number(tokens[++i]);check(Number.isSafeInteger(c)&&Math.abs(c)<2**31);s.push(v(c))}
 else if(op.endsWith('.add')||op.endsWith('.sub')){let b=s.pop(),a=s.pop();s.push(plus(a,b,op.endsWith('.add')?1:-1))}
 else if(op==='i32.shl'){const b=s.pop();check(Array.isArray(b)&&constant(b)&&b[0]>=0&&b[0]<=12);s.push(scale(s.pop(),2**b[0]))}
 else if(/\.(ne|lt_u|gt_u|ge_u|lt_s)$/.test(op)){const b=s.pop(),a=s.pop();check(Array.isArray(a)&&Array.isArray(b));s.push({op:op.slice(4),a,b,type})}
 else if(op==='if'){check(!test&&!stores.length&&equal(env,base));test=condition();pre=true}
 else if(op==='br_if'){check(!test&&tokens[++i]==='0'&&i===tokens.length-1);test=condition()}
 else if(op==='br'){check(pre&&tokens.slice(i).join(' ')==='br 1 end');break}
 else if(op.includes('.load')){loaded++;s.push({addr:s.pop(),width:width(op)})}
 else if(op.includes('.store')){const value=s.pop(),addr=s.pop();check(Array.isArray(addr)&&value);stores.push({addr,value,width:width(op),type})}
 else throw no
 }
 check(test&&stores.length&&!s.length&&(!pre||tokens.slice(-3).join(' ')==='br 1 end'))
 const changes=env.map((a,i)=>sub(a,base[i])).map(a=>constant(a)?a[0]:null)
 function delta(a){check(Array.isArray(a));return a.slice(1).reduce((n,c,i)=>{check(!c||changes[i]!==null);return n+c*changes[i]},0)}
 for(const a of env)delta(a)
 const first=stores[0],copy=!!loaded,step=delta(first.addr),unit=first.width,span=unit*stores.length
 check(Math.abs(step)===span&&(!copy||loaded===stores.length))
 const pattern=first.value
 const diffs=stores.map(({addr,value,width,type})=>{
 check(width===unit&&type===first.type)
 const diff=sub(addr,first.addr);check(constant(diff))
 if(copy){check(value.width===unit&&equal(sub(value.addr,pattern.addr),diff)&&delta(value.addr)===step)}
 else check(equal(value,pattern)&&delta(value)===0)
 return diff[0]
 }).sort((a,b)=>a-b)
 check(diffs.every((x,j)=>x===diffs[0]+unit*j))
 const ordered=copy&&stores.every((row,j)=>sub(row.addr,first.addr)[0]===j*unit*Math.sign(step))
    && f.ops.filter(x=>x.includes('.load')||x.includes('.store')).every((x,j)=>x.includes(j%2?'.store':'.load'))
 const dst=plus(first.addr,v(diffs[0])),src=copy?plus(pattern.addr,v(diffs[0])):null
 const {op,a,b,type}=test
 let counter,limit,q,round='exact'
 const da=delta(a),db=delta(b)
 check((da===0)!==(db===0))
 const init=(e,d)=>plus(e,v(pre?0:-d))
 if(op==='ne'){
 const start=da?init(a,da):init(b,db),stop=da?b:a
 q=da||db;counter=q<0?start:stop;limit=q<0?stop:start;q=Math.abs(q)
 }else if(op==='lt_u'||op==='lt_s'){
 check(da>0&&!db&&type==='i32')
 counter=b;limit=init(a,da);q=da;round=pre?'exact':'up'
 }else if(op==='ge_u'||op==='gt_u'){
 check(da<0&&constant(b)&&b[0]===-da-(op==='gt_u'?1:0)&&type==='i32')
 counter=init(a,da);limit=v();q=-da;round='down'
 }else throw no
 check(q>=1&&q<=4096&&type&&(copy||unit===8||unit===4||unit===1))
 return {copy,ordered,step,unit,span,dst,src,pattern:copy?null:pattern,patternType:first.type,pre,env,changes,counter,limit,q,round,type}
}
const models=[]
for(const f of all)try{models.push({...f,m:infer(f)})}catch(e){if(e!==no)throw e}
const direct=(a,j)=>a.every((x,i)=>x===+(i===j+1))
const donors=models.filter(({t,m})=>!m.pre&&m.step>0&&m.span===m.unit&&m.round==='exact'&&
 direct(m.dst,0)&&constant(m.limit)&&!m.limit[0]&&direct(m.counter,t.length-1)&&t.every(x=>x==='i32')&&
 (m.copy?t.length===3&&direct(m.src,1)&&m.unit===1:
 (t.length===3&&direct(m.pattern,1))||(t.length===2&&constant(m.pattern)&&m.unit===8)))
console.log('Kernels',donors.map(f=>f.id))
function sameWidth(f,g){
 const a=f.m,b=g.m
 if(!a.ordered||!b.ordered||g.at>=7||g.t.join()!=='i32,i32,i32'||b.pre||b.span!==b.unit||a.unit!==b.unit||Math.sign(a.step)!==Math.sign(b.step))return
 if(b.round==='up'&&direct(b.dst,0)&&direct(b.src,1)&&direct(b.limit,0)&&direct(b.counter,2)&&b.q===b.unit)return 'end'
 if(b.round==='exact'&&b.step<0&&direct(b.counter,1)&&constant(b.limit)&&!b.limit[0]&&b.q===b.unit&&equal(b.dst,[-b.unit,1,1,0])&&equal(b.src,[-b.unit,0,1,1]))return 'reverse'
}
const specs=[],desc=[]
function adapter(f,g,shape){
 const {m,t,w}=f,n=t.length,N=n,L=n+1,D=n+2,S=n+3
 const get=i=>'local.get '+i,set=i=>'local.set '+i
 function expr(a,type='i32'){
 const terms=[]
 if(a[0])terms.push(type+'.const '+a[0])
 for(const [j,c] of a.slice(1).entries())if(c){
 check(t[j]===type)
 terms.push(get(j)+(c===1?'':' '+type+'.const '+c+' '+type+'.mul'))
 }
 return terms.length?terms.join(' ')+(' '+type+'.add').repeat(terms.length-1):type+'.const 0'
 }
 const wide=(a,type='i32')=>expr(a,type)+(type==='i32'?' i64.extend_i32_u':'')
 const hi=wide(m.counter,m.type),lo=wide(m.limit,m.type)
 const count=hi+' '+lo+' i64.sub'+(m.round==='up'?' i64.const '+(m.q-1)+' i64.add':'')+' i64.const '+m.q+' i64.div_u'
 const pre=[count,set(N),get(N),'i64.const',m.span,'i64.mul',set(L)]
 const guard=[hi+' i64.const 2147483647 i64.le_u',hi+' '+lo+' i64.gt_u',get(N)+' i64.const 0 i64.gt_u',get(N)+' i64.const '+Math.floor(16777216/m.span)+' i64.le_u']
 if(m.round==='exact')guard.push(hi+' '+lo+' i64.sub i64.const '+m.q+' i64.rem_u i64.eqz')
 function range(a,j){
 pre.push(wide(a))
 if(m.step<0)pre.push(get(L),'i64.sub i64.const',m.span,'i64.add')
 pre.push(set(j))
 guard.push(get(j)+' i64.const 4294967295 i64.le_u',get(j)+' '+get(L)+' i64.add memory.size 0 i64.extend_i32_u i64.const 16 i64.shl i64.le_u')
 }
 range(m.dst,D)
 if(m.copy){
 range(m.src,S)
 if(shape==='end')guard.push(get(D)+' '+get(L)+' i64.add i64.const 4294967295 i64.le_u')
 if(!shape)guard.push(get(D)+' '+get(L)+' i64.add '+get(S)+' i64.le_u '+get(S)+' '+get(L)+' i64.add '+get(D)+' i64.le_u i32.or')
 }
 const args=[get(D),'i32.wrap_i64']
 const value=m.copy?get(S)+' i32.wrap_i64':expr(m.pattern,m.patternType)
 const len=get(L)+' i64.const '+g.m.unit+' i64.div_u i64.const '+g.m.q+' i64.mul i32.wrap_i64'
 if(shape==='end')args.push(value,get(D),get(L),'i64.add i32.wrap_i64')
 else if(shape==='reverse')args.push(get(L),'i32.wrap_i64',value)
 else if(g.t.length===3)args.push(value,len);else args.push(len,value)
 const post=[]
 for(const j of w){
 const type=t[j],a=m.env[j],step=a.slice(1).reduce((s,c,i)=>s+c*m.changes[i],0)
 post.push(expr(a,type))
 if(step)post.push(get(N),type==='i32'?'i32.wrap_i64':'',type+'.const 1',type+'.sub',type+'.const '+step,type+'.mul',type+'.add')
 }
 return [pre.join(' '),guard.join(' ')+(' i32.and').repeat(guard.length-1),args.join(' '),post.join(' ')]
}
for(const f of models.filter(x=>x.at>=7)){
 const aligned=!strict&&f.m.copy&&models.find(g=>sameWidth(f,g))
 const shape=aligned?sameWidth(f,aligned):null
 const g=aligned||donors.find(x=>x.at<f.at&&x.m.copy===f.m.copy&&(f.m.copy||(x.m.unit===f.m.unit&&x.m.patternType===f.m.patternType)))
 if(!g)continue
 try{
 const code=adapter(f,g,shape),kind=f.m.copy?'copy':'fill'
 const lift=g.t.length===2?g.m.pattern[0]:'nil'
 specs.push('("'+f.id+'" "'+g.id+'" :'+kind+' '+lift+' '+code.map(c=>'('+c+')').join(' ')+')')
 desc.push({target:f.id,provider:g.id,kind,shape,model:f.m})
 }catch(e){if(e!==no)throw e}
}
fs.writeFileSync(prefix+'adapters.sexp','(\n'+specs.join('\n')+'\n)\n')
fs.writeFileSync(prefix+'models.json',JSON.stringify(desc,null,2))
console.log(desc.map(x=>x.target+' '+x.kind+' '+x.provider))
