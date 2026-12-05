import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { resolve, dirname } from 'node:path';
import { createHash } from 'node:crypto';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const command = process.env.MOON || 'moon';
const built = spawnSync(command, ['build', '--target', 'js', '--release'], { cwd: root, stdio: 'inherit' });
if (built.error) { console.error('MoonBit toolchain missing. Install from https://www.moonbitlang.com/download or set MOON.'); process.exit(2); }
if (built.status !== 0) process.exit(built.status || 2);
const candidates = ['_build/js/release/build/api/api.js', 'target/js/release/build/api/api.js'];
const output = candidates.map(p => resolve(root,p)).find(existsSync);
if (!output) throw new Error('Linked api.js not found; inspect moon build output.');
copyFileSync(output, resolve(root, 'web/engine.js'));
const hash = createHash('sha256').update(readFileSync(output)).digest('hex');
writeFileSync(resolve(root,'web/engine-meta.json'), JSON.stringify({version:'0.1.0',backend:'MoonBit → JavaScript',sha256:hash},null,2)+'\n');
console.log(`MoonBit engine built: ${hash.slice(0,16)}`);
