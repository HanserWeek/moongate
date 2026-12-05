import {test} from 'node:test';
import assert from 'node:assert/strict';
import {infer,validate,compare,redact,execute} from '../sdk/index.mjs';
import {scenarios} from '../web/examples.js';

const cases = [
  [true,null,true],[false,0,false],[{type:'integer'},1,true],[{type:'integer'},1.5,false],
  [{type:'number'},1,true],[{type:'boolean'},false,true],[{type:'null'},null,true],
  [{type:'object'},[],false],[{type:'array'},{},false],[{type:['string','null']},null,true],
  [{minimum:2},2,true],[{minimum:2},1.9,false],[{maximum:2},2.1,false],
  [{minLength:2},'月🚀',true],[{maxLength:1},'🚀',true],[{minLength:1},'',false],
  [{minLength:100},[],true],[{maxItems:0},[],true],[{minItems:1},[],false],
  [{items:{type:'integer'}},[1,2],true],[{items:false},[1],false],
  [{properties:{id:{type:'integer'}}},{id:'1'},false],
  [{required:['id']},{},false],[{required:['id']},{id:null},true],
  [{additionalProperties:false},{x:1},false],
  [{properties:{x:true},additionalProperties:false},{x:1},true],
  [{additionalProperties:{type:'string'}},{x:'yes'},true],
  [{additionalProperties:{type:'string'}},{x:1},false],
  [{enum:[null,1,'a']},null,true],[{enum:[1]},1.0,true],[{enum:[1]},'1',false],
  [{const:{a:1,b:[2]}},{b:[2],a:1},true],
  [{anyOf:[{type:'string'},{minimum:1,type:'number'}]},0,false],
  [{type:'object',properties:JSON.parse('{"__proto__":{"type":"string"}}'),additionalProperties:false},JSON.parse('{"__proto__":1}'),false],
];
for(const [i,[schema,value,expected]] of cases.entries())test(`contract corpus ${i+1}`,()=>{
  const result=validate(schema,value);assert.equal(result.ok,true);assert.equal(result.valid,expected,JSON.stringify({schema,value,result}));
});

test('all shipped scenarios run through the production engine',()=>{
  for(const example of scenarios.validate)assert.equal(validate(example.left,example.right).ok,example.left.pattern===undefined);
  for(const example of scenarios.infer){const result=infer(example.left);assert.equal(result.ok,true);for(const sample of example.left)assert.equal(validate(result.schema,sample).valid,true);}
  for(const example of scenarios.compare)assert.equal(compare(example.left,example.right).ok,true);
  for(const example of scenarios.redact)assert.equal(redact(example.left).ok,true);
});

test('inference accepts seeded heterogeneous observations and is order independent',()=>{
  let seed=20261205;
  const random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/2**32;};
  for(let trial=0;trial<40;trial++){
    const samples=Array.from({length:1+Math.floor(random()*8)},(_,i)=>({id:i,value:random()<.5?null:random()<.5?'moon':i/3,...(random()<.5?{}:{tags:[i,'api']})}));
    const a=infer(samples),b=infer([...samples].reverse());assert.deepEqual(a.schema,b.schema);
    for(const sample of samples)assert.equal(validate(a.schema,sample).valid,true);
  }
});

test('compatible results have no counterexample in a bounded independent value corpus',()=>{
  const schemas=[true,false,{},...['integer','number','string','object','array','null','boolean'].map(type=>({type})),{type:'number',minimum:0},{type:'number',maximum:1},{type:'string',minLength:1},{type:'array',items:{type:'integer'}},{type:'object',properties:{id:{type:'integer'}},additionalProperties:false},{type:'object',required:['id']},{enum:[1,2]},{const:1}];
  const values=[null,true,false,-1,0,1,.5,2,'','x',[],[1],[null],{}, {id:1},{id:'x'},{extra:true}];
  let pairs=0;
  for(const old of schemas)for(const next of schemas){
    const report=compare(old,next);assert.equal(report.ok,true);
    if(report.compatible===true)for(const value of values)if(validate(old,value).valid)assert.equal(validate(next,value).valid,true,JSON.stringify({old,next,value,report}));
    for(const witness of report.witnesses){assert.equal(validate(old,witness.value).valid,true);assert.equal(validate(next,witness.value).valid,false);}
    pairs++;
  }
  assert.equal(pairs,324);
});

test('raw boundary preserves duplicate-key errors and enforces input limits',()=>{
  assert.equal(JSON.parse(execute('{"op":"validate","schema":true,"value":{"x":1,"x":2}}')).error.code,'invalid_json');
  assert.equal(JSON.parse(execute(' '.repeat(1048577))).error.code,'input_limit');
  assert.equal(JSON.parse(execute('{"op":"validate","schema":{"pattern":"x"},"value":"x"}')).error.code,'invalid_schema');
});

test('report limit never becomes a false pass',()=>{
  const report=validate({type:'array',items:{type:'integer'}},Array(210).fill('bad'));
  assert.equal(report.valid,false);assert.equal(report.issues.length,200);assert.equal(report.limit_reached,true);
});

test('redaction is immutable, preserves benign values, and is idempotent',()=>{
  const input={users:[{Email:'fake@example.test',id:1}],TOKEN:{nested:'secret'},free_text:'not automatically scrubbed'};
  const original=structuredClone(input),result=redact(input);
  assert.deepEqual(input,original);assert.equal(result.value.users[0].id,1);assert.equal(result.value.TOKEN,'[REDACTED]');
  assert.equal(result.value.free_text,input.free_text);assert.deepEqual(redact(result.value).value,result.value);
});
