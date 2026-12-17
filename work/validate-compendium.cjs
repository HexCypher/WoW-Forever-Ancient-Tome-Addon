const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict'),{spawnSync}=require('node:child_process');
const modules='C:/Users/nullg/Documents/Codex/2026-12-04/brotherhood-director-world-of-warcraft-addon/work/test-tools/node_modules';
const lua=require(path.join(modules,'luaparse'));
const root='outputs/AncientTome';
const toc=fs.readFileSync(root+'/AncientTome.toc','utf8');
const files=toc.split(/\r?\n/).filter(s=>s&&!s.startsWith('#'));
for(const file of files){const p=path.join(root,file);assert(fs.existsSync(p),file);if(file.endsWith('.lua'))lua.parse(fs.readFileSync(p,'utf8'),{luaVersion:'5.1'});}
assert(toc.includes('Interface: 16001'));
console.log(`PASS: ${files.length} manifest files exist; Lua sources parse as 5.1.`);
const result=spawnSync(process.execPath,[path.join(modules,'fengari-node-cli/src/lua-cli.js'),'work/auction-tooltip-tests.lua'],{encoding:'utf8'});
process.stdout.write(result.stdout);process.stderr.write(result.stderr);assert.equal(result.status,0);assert.match(result.stdout,/AUCTION TOOLTIPS PASSED/);
for(const [name,w,h]of[['OpenBook',2048,1024],['Cover',1024,1024],['Capitals',512,256]]){
 const b=fs.readFileSync(root+'/Media/'+name+'.tga');assert.equal(b.length,18+w*h*4);
 assert.equal(b[2],2);assert.equal(b[16],32);assert.equal(b[17],8);
 assert.equal(b.readUInt16LE(12),w);assert.equal(b.readUInt16LE(14),h);
}
console.log('PASS: original illustrated textures intact. No live-client compatibility inferred.');
