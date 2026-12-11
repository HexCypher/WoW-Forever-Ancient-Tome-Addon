// Input: audited MIT Data.lua from ReagentSkillTips, never executed as code.
const fs=require('node:fs'),assert=require('node:assert/strict');
const pin='5ac8bd081aff23131bd112d5e74fbcfa68fc3b0f';
const source=fs.readFileSync('work/research/ReagentSkillTips-Data.lua','utf8');
assert(source.includes('Copyright (c) 2026 Pimptasty')&&source.includes('MIT License'));
assert(source.includes('Forever build 1.60.1.70938'));
const names={129:'First Aid',164:'Blacksmithing',165:'Leatherworking',171:'Alchemy',185:'Cooking',186:'Mining',197:'Tailoring',202:'Engineering',333:'Enchanting',40:'Poisons',182:'Herbalism',356:'Fishing',393:'Skinning'};
const material=new Map();let profession,recipes=0;
for(const line of source.split(/\r?\n/)){
 const group=line.match(/^R\[(\d+)\] =/);if(group){profession=Number(group[1]);continue;}
 const recipe=line.match(/^\[(\d+)\]=\{.*?r=\{([^}]*)\}/);if(!recipe)continue;
 assert(names[profession],`Unknown profession ${profession}`);recipes++;
 for(const item of recipe[2].matchAll(/\[(\d+)\]=(\d+)/g)){
  if(+item[2]<=0)continue;const id=Number(item[1]);
  if(!material.has(id))material.set(id,new Set());material.get(id).add(profession);
 }
}
assert.equal(recipes,2511);assert.equal(material.size,588);assert.deepEqual([...material.get(2677)],[185]);
const lines=['-- Compact item-to-profession index derived 2026-12-09; no recipe UI/code imported.',
 '-- ReagentSkillTips 1.9.0, commit '+pin,
 '-- Recipe data: LibProfessionDB v1.10.1, Forever build 1.60.1.70938.',
 '-- Copyright (c) 2026 Fenthras; Copyright (c) 2026 Pimptasty. MIT, see THIRD_PARTY.txt.',
 'local _, T = ...','T.CraftingUses = {','    professions = {',
 ...Object.entries(names).map(([id,name])=>`        [${id}] = "${name}",`),
 '    },','    items = {',
 ...[...material].sort((a,b)=>a[0]-b[0]).map(([id,ps])=>`        [${id}] = {${[...ps].sort((a,b)=>a-b).join(',')}},`),
 '    },','}',''];
const target='outputs/AncientTome/Data/CraftingUses.lua',output=lines.join('\n');
if(process.argv.includes('--check'))assert.equal(fs.readFileSync(target,'utf8').replace(/\r\n/g,'\n').trimEnd(),output.trimEnd());
else fs.writeFileSync(target,output);
console.log(`PASS: ${recipes} source recipes reduced to ${material.size} item-to-profession records; Boar Ribs maps to Cooking.`);
