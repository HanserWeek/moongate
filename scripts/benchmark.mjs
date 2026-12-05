import {performance} from 'node:perf_hooks';
import {cpus} from 'node:os';
import {infer,validate,compare} from '../sdk/index.mjs';
const rows=Array.from({length:500},(_,id)=>({id,name:`record-${id}`,active:id%2===0,tags:['moonbit','api']}));
const schema={type:'array',items:{type:'object',properties:{id:{type:'integer'},name:{type:'string'},active:{type:'boolean'},tags:{type:'array',items:{type:'string'}}},required:['id','name','active','tags'],additionalProperties:false}};
const old={type:'object',properties:{role:{enum:['reader','editor']}},required:['role'],additionalProperties:false};
const next={...old,properties:{role:{enum:['reader']}}};
console.log(`Node ${process.version}; ${process.platform}/${process.arch}; ${cpus()[0]?.model}`);
console.log('Includes JSON serialization, parsing and MoonBit execution. Local measurements; no cross-language speed claim.');
for(const [name,run] of [['validate 500 records',()=>validate(schema,rows)],['infer 500 observations',()=>infer(rows)],['compare + verified witnesses',()=>compare(old,next)]]){
  for(let i=0;i<10;i++)run();
  const times=[];
  for(let i=0;i<100;i++){const t=performance.now();run();times.push(performance.now()-t);}
  times.sort((a,b)=>a-b);console.log(`${name}: median=${times[49].toFixed(3)}ms p95=${times[94].toFixed(3)}ms n=100`);
}
