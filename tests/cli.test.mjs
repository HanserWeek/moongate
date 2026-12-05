import {test} from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {resolve,dirname} from 'node:path';
const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
function cli(args,input){const p=spawnSync(process.execPath,['bin/moongate.mjs',...args],{cwd:root,input,encoding:'utf8'});return {...p,report:p.stdout?JSON.parse(p.stdout):null};}
test('CLI returns 0 for valid fixture and 1 for rejected fixture',()=>{
  assert.equal(cli(['validate','examples/user.schema.json','examples/user.valid.json']).status,0);
  const invalid=cli(['validate','examples/user.schema.json','examples/user.invalid.json']);assert.equal(invalid.status,1);assert.equal(invalid.report.issues.length,3);
});
test('CLI returns verified breaking-change witnesses and response mode',()=>{
  const result=cli(['compare','examples/user.schema.json','examples/user.next.schema.json']);assert.equal(result.status,1);assert.ok(result.report.witnesses.length);
  const response=cli(['compare','examples/user.schema.json','examples/user.next.schema.json','--mode','response']);assert.equal(response.status,1);assert.equal(response.report.mode,'response');assert.ok(response.report.witnesses.some(w=>w.rejected_by.some(i=>i.code==='additionalProperties'&&i.path==='/region')));
});
test('CLI infers JSONL, redacts stdin, and preserves duplicate keys',()=>{
  assert.equal(cli(['infer','examples/observations.jsonl','--jsonl']).report.sample_count,3);
  const result=cli(['redact','-'],'{"email":"demo@example.test","id":42}');assert.equal(result.status,0);assert.equal(result.report.value.email,'[REDACTED]');
  const duplicate=cli(['validate','examples/user.schema.json','-'],'{"id":1,"id":2}');assert.equal(duplicate.status,2);assert.equal(duplicate.report.error.code,'invalid_json');
});
test('CLI rejects malformed input, invalid schemas, unknown flags and missing files',()=>{
  assert.equal(cli(['redact','-'],'{').status,2);
  assert.equal(cli(['validate','-','examples/user.valid.json'],'{"type":"unknown"}').status,2);
  assert.equal(cli(['redact','examples/private.fixture.json','--unknown']).status,2);
  assert.equal(cli(['redact','DOES-NOT-EXIST.json']).status,2);
});
