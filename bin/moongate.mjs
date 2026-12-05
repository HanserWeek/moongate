#!/usr/bin/env node
import { readFileSync } from 'node:fs';
import { execute } from '../web/engine.js';

const help = `MoonGate — local JSON contracts powered by MoonBit

  moongate infer sample.json [sample2.json ...]
  moongate infer observations.jsonl --jsonl
  moongate validate schema.json value.json
  moongate compare old.json next.json [--mode input|response]
  moongate redact value.json [--keys email,token,custom_name]

Use - for one input from stdin. Reports are JSON.
Exit 0: pass; 1: validation failure, potential breaking change or review; 2: input/schema error.
Redaction matches field names only; inspect output before sharing it.
`;
const argv = process.argv.slice(2);
if (!argv.length || argv.includes('--help') || argv.includes('-h')) { console.log(help); process.exit(0); }
if (argv[0] === '--version') { console.log('0.1.0'); process.exit(0); }
try {
  const op = argv.shift();
  const positional = [];
  const options = {};
  while (argv.length) {
    const token = argv.shift();
    if (token === '--jsonl') options.jsonl = true;
    else if (token === '--mode' || token === '--keys') {
      if (!argv.length || argv[0].startsWith('--')) throw new Error(`Missing value for ${token}`);
      options[token.slice(2)] = argv.shift();
    } else if (token.startsWith('--')) throw new Error(`Unknown option: ${token}`);
    else positional.push(token);
  }
  if (positional.filter(p=>p==='-').length>1) throw new Error('stdin can only be used once');
  const read = name => {
    const buffer = readFileSync(name === '-' ? 0 : name);
    if (buffer.length>1048576) throw new Error('An input file exceeds 1 MiB');
    return buffer.toString('utf8').replace(/^\uFEFF/,'');
  };
  const requireCount = count => { if(positional.length!==count) throw new Error(`Expected ${count} input files; see --help`); };
  let request;
  if(op==='infer') {
    if (!positional.length) throw new Error('Provide at least one sample');
    if (options.keys || options.mode) throw new Error('Unsupported option for infer');
    const samples = positional.flatMap(p=>options.jsonl ? read(p).split(/\r?\n/).filter(s=>s.trim()) : [read(p)]);
    request = `{"op":"infer","samples":[${samples.join(',')}]}`;
  } else if(op==='validate') {
    requireCount(2);
    if(Object.keys(options).length) throw new Error('validate accepts no options');
    request = `{"op":"validate","schema":${read(positional[0])},"value":${read(positional[1])}}`;
  } else if(op==='compare') {
    requireCount(2);
    if(options.keys || options.jsonl) throw new Error('Unsupported option for compare');
    request = `{"op":"compare","old":${read(positional[0])},"next":${read(positional[1])},"mode":${JSON.stringify(options.mode || 'input')}}`;
  } else if(op==='redact') {
    requireCount(1);
    if(options.mode || options.jsonl) throw new Error('Unsupported option for redact');
    const extra = options.keys===undefined ? '' : `,"keys":${JSON.stringify(options.keys.split(',').map(s=>s.trim()).filter(Boolean))}`;
    request = `{"op":"redact","value":${read(positional[0])}${extra}}`;
  } else throw new Error(`Unknown command: ${op}`);
  // Keep original JSON source: duplicate keys are detected by the MoonBit parser.
  const result = JSON.parse(execute(request));
  console.log(JSON.stringify(result,null,2));
  process.exitCode = !result.ok ? 2 : result.valid === false || result.compatible === false || result.verdict === 'review' ? 1 : 0;
} catch (error) {
  console.error(JSON.stringify({ok:false,error:{code:'cli_error',message:error.message}}));
  process.exitCode = 2;
}
