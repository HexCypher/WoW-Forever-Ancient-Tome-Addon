const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const modules = 'C:/Users/nullg/Documents/Codex/2026-12-04/brotherhood-director-world-of-warcraft-addon/work/test-tools/node_modules';
const lua = require(path.join(modules, 'luaparse'));
const root = path.resolve('outputs/AncientTome');
const toc = fs.readFileSync(path.join(root, 'AncientTome.toc'), 'utf8');
const files = toc.split(/\r?\n/).filter(s=>s && !s.startsWith('#'));
for(const file of files) {
  assert(fs.existsSync(path.join(root,file)), `Missing TOC file: ${file}`);
  if(file.endsWith('.lua')) lua.parse(fs.readFileSync(path.join(root,file),'utf8'), {luaVersion:'5.1'});
}
console.log('PASS: all four loaded Lua files parse as Lua 5.1; all TOC files exist.');
const api = fs.readFileSync('work/reference/functions.txt', 'utf8');
const native = new Set([...api.matchAll(/^(\w+)\(/gm)].map(m=>m[1]));
const custom = new Set();
const sources = files.filter(s=>s.endsWith('.lua')).map(s=>fs.readFileSync(path.join(root,s),'utf8')).join('\n');
for(const match of sources.matchAll(/function Tome:(\w+)/g)) custom.add(match[1]);
const methods = new Set([...sources.matchAll(/:(\w+)\(/g)].map(m=>m[1]));
// GameTooltip's Lua/C hybrid methods are used by Blizzard but omitted from the generated index.
const tooltipSource=fs.readFileSync('work/reference/GameTooltip.lua','utf8');
for(const method of ['SetOwner','AddLine']) {
 assert(tooltipSource.includes(':'+method+'('), 'Missing Blizzard tooltip usage: '+method);
 native.add(method);
}
const unmatched = [...methods].filter(m=>!custom.has(m) && !native.has(m));
assert.deepEqual(unmatched, [], 'Native methods absent from current Forever API index');
console.log(`PASS: ${methods.size-custom.size} native method names present in Forever API index.`);
for(const [name,w,h] of [['OpenBook',2048,1024],['Cover',1024,1024]]) {
 const buf = fs.readFileSync(path.join(root,'Media',name+'.tga'));
 assert.equal(buf[2],2);assert.equal(buf[16],32);assert.equal(buf[17],8);
 assert.equal(buf.readUInt16LE(12),w);assert.equal(buf.readUInt16LE(14),h);
 assert.equal(buf.length,18+w*h*4);
 assert.equal(buf[21],0,'Transparent lower left corner');
 const center=18+((h>>1)*w+(w>>1))*4; assert(buf[center+3]>240);
}
console.log('PASS: both TGA textures have valid dimensions, byte counts, and alpha.');
const result=spawnSync(process.execPath,[path.join(modules,'fengari-node-cli/src/lua-cli.js'),'work/tests.lua'],{encoding:'utf8'});
process.stdout.write(result.stdout);process.stderr.write(result.stderr);
assert.equal(result.status,0,'Lua simulation failed');
assert.match(result.stdout,/ALL BEHAVIOR CHECKS PASSED/);

// Export the actual Lua content table, so the visual preview cannot drift in its text.
function literal(n) {
 if(n.type==='StringLiteral') return JSON.parse(n.raw);
 if(n.type==='NumericLiteral') return n.value;
 if(n.type==='TableConstructorExpression') {
   if(n.fields.every(f=>f.type==='TableValue')) return n.fields.map(f=>literal(f.value));
   return Object.fromEntries(n.fields.map(f=>[f.key.name,literal(f.value)]));
 }
 throw new Error('Unexpected content node '+n.type);
}
const ast=lua.parse(fs.readFileSync(path.join(root,'Content.lua'),'utf8'),{luaVersion:'5.1'});
const data=literal(ast.body.find(n=>n.type==='AssignmentStatement').init[0]);
fs.writeFileSync('work/content.json',JSON.stringify(data,null,2));
