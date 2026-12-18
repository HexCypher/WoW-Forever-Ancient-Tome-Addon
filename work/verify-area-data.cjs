// Read-only check against the installed QuestieDB baked metadata. No source data
// is copied into the addon. This does not emulate client dynamic corrections.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const modules='C:/Users/nullg/Documents/Codex/2026-12-04/brotherhood-director-world-of-warcraft-addon/work/test-tools/node_modules';
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(path.join(modules,'fengari'));
const root=process.argv[2]||'C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/QuestieDB';
const metadata=new Map();
for(const line of fs.readFileSync(path.join(root,'QuestieDB_Forever.toc'),'utf8').split(/\r?\n/)){
 const m=line.match(/^## (X-[^:]+): (.*)$/);if(m)metadata.set(m[1],m[2]);
}
function stored(key){
 let value=metadata.get(key);if(value?.startsWith('~')){const match=value.match(/^~(\d+)~$/);assert(match);const n=Number(match[1]);value=Array.from({length:n},(_,i)=>{const s=metadata.get(key+'-'+(i+1));assert(s);return s;}).join('');}return value;
}
function decode(base64){
 if(!base64)return null;
 const b=Buffer.from(base64,'base64');let offset=0;
 function read(){
  const head=b[offset++],major=head>>5,extra=head&31;let n;
  if(major===7){if(extra===20)return false;if(extra===21)return true;if(extra===22||extra===23)return null;
   if(extra===25){const half=b.readUInt16BE(offset);offset+=2;const sign=(half&32768)?-1:1,exp=(half>>10)&31,mant=half&1023;return sign*(exp===0?2**-14*(mant/1024):exp===31?(mant?NaN:Infinity):2**(exp-15)*(1+mant/1024));}
   if(extra===26){const v=b.readFloatBE(offset);offset+=4;return v;}if(extra===27){const v=b.readDoubleBE(offset);offset+=8;return v;}
   throw Error('Unsupported CBOR simple value '+extra);
  }
  if(extra<24)n=extra;else if(extra===24)n=b[offset++];else if(extra===25){n=b.readUInt16BE(offset);offset+=2;}
  else if(extra===26){n=b.readUInt32BE(offset);offset+=4;}else if(extra===27){n=Number(b.readBigUInt64BE(offset));offset+=8;assert(Number.isSafeInteger(n));}
  else throw Error('Unsupported CBOR length');
  if(major===0)return n;if(major===1)return -1-n;
  if(major===2||major===3){const s=b.subarray(offset,offset+n);offset+=n;return s.toString('utf8');}
  if(major===4)return Array.from({length:n},read);
  if(major===5){const map=new Map();for(let i=0;i<n;i++)map.set(read(),read());return map;}
  if(major===6)return read();throw Error('Unsupported CBOR major '+major);
 }
 const result=read();assert.equal(offset,b.length);return result;
}
const schema={},ids={},scalar=new Map();
for(const kind of ['Quest','Npc','Item','Object']){
 const source=fs.readFileSync(path.join(root,'src/meta',kind.toLowerCase()+'Meta.lua'),'utf8');
 schema[kind]=Object.fromEntries([...source.matchAll(/\['([^']+)'\]\s*=\s*(\d+)/g)].map(m=>[m[1],Number(m[2])]));
 ids[kind]=[...metadata.keys()].map(k=>k.match(new RegExp('^X-'+kind+'-(\\d+)-S$'))).filter(Boolean).map(m=>Number(m[1])).sort((a,b)=>a-b);
}
function field(kind,id,name){
 const key='X-'+kind+'-'+id+'-S';let row=scalar.get(key);if(!row){row=decode(stored(key));if(!row)return null;scalar.set(key,row);}
 const index=schema[kind][name];assert(index,'Unknown field '+kind+'.'+name);
 const value=(row instanceof Map?row.get(index):row[index-1])??decode(stored('X-'+kind+'-'+id+'-'+index));
 if(name==='name' && value && typeof value!=='string')throw Error('Unexpected name '+kind+' '+id+' '+JSON.stringify(value));
 return value;
}
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
function push(value){
 if(value===null||value===undefined)lua.lua_pushnil(L);
 else if(typeof value==='string')lua.lua_pushstring(L,to_luastring(value));
 else if(typeof value==='number')lua.lua_pushnumber(L,value);
 else if(typeof value==='boolean')lua.lua_pushboolean(L,value);
 else{lua.lua_newtable(L);const pairs=value instanceof Map?[...value]:Array.isArray(value)?value.map((v,i)=>[i+1,v]):Object.entries(value);
  for(const [k,v]of pairs){push(k);push(v);lua.lua_settable(L,-3);}}
}
function expose(name,fn){lua.lua_pushjsfunction(L,()=>{try{return fn();}catch(e){return lauxlib.luaL_error(L,to_luastring(String(e)));}});lua.lua_setglobal(L,to_luastring(name));}
expose('ReadField',()=>{const kind=to_jsstring(lua.lua_tostring(L,1)),id=lua.lua_tonumber(L,2),name=to_jsstring(lua.lua_tostring(L,3));push(field(kind,id,name));return 1;});
expose('ReadIDs',()=>{push(ids[to_jsstring(lua.lua_tostring(L,1))]);return 1;});
expose('EntityExists',()=>{push(metadata.has('X-'+to_jsstring(lua.lua_tostring(L,1))+'-'+lua.lua_tonumber(L,2)+'-S'));return 1;});
function run(source,name){
 let status=lauxlib.luaL_loadbuffer(L,to_luastring(source),null,to_luastring(name));
 if(status===lua.LUA_OK)status=lua.lua_pcall(L,0,0,0);
 if(status!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(L,-1)));
}
run(`
unpack=table.unpack
T={db={knowledge={}},account={modules={}},Diagnostics={Record=function(_,...)print(...)end}}
GetServerTime=function()return 1 end
InCombatLockdown=function()return false end
UnitFactionGroup=function()return "Horde" end
UnitLevel=function()return 15 end
C_AddOns={GetAddOnMetadata=function()return "Forever" end}
C_Map={GetAreaInfo=function(id)return ({[1637]="Orgrimmar",[1497]="Undercity",[1638]="Thunder Bluff",[14]="Durotar"})[id] or ("Area "..id) end}
C_QuestLog={IsOnQuest=function()return false end,IsQuestFlaggedCompleted=function()return false end}
jobs={};C_Timer={NewTimer=function(_,fn)local j={fn=fn,Cancel=function(self)self.cancelled=true end};jobs[#jobs+1]=j;return j end}
zone={private={}}
QuestieLoader={ImportModule=function(_,name)if name=="ZoneDB"then return zone else return {Current=1,Wotlk=3,Cata=4}end end}
LibQuestieDB={RequireContract=function()return true end,ModeIndicator={GetStatus=function()return{mode="baked"}end},Support={Get=function()return zone end}}
for _,kind in ipairs({"Quest","Npc","Item","Object"})do
 local k=kind;LibQuestieDB[k]={Get=function(id,field)return ReadField(k,id,field)end,GetAllIds=function()return ReadIDs(k)end,Exists=function(id)return EntityExists(k,id)end}
end
`,'harness');
for(const name of ['dungeons','areaIdToUiMapId','subZoneToParentZone'])run(fs.readFileSync(path.join(root,'support/Forever/Zones',name+'.lua'),'utf8'),name);
for(const name of ['Core/Compat.lua','Core/Registry.lua','Core/Logic.lua','Data/QuestieDB.lua','Data/Factions.lua','Core/AreaPlanner.lua','Data/ReportedDrops.lua','Data/DungeonLoot.lua']){
 const source=fs.readFileSync('outputs/AncientTome/'+name,'utf8');run('(function(...)\n'+source+'\nend)("AncientTome",T)',name);
}
run(`
local results
T.AreaPlanner:Scan(2437,function(plan,err)assert(plan,err);results=plan end)
local batches=0
while #jobs>0 do local j=table.remove(jobs,1);if not j.cancelled then j.fn()end;batches=batches+1;assert(batches<10000)end
assert(results,"Scan did not complete")
local seen={}
for _,q in ipairs(results.quests)do
 seen[q.id]=true
 print("RFC "..q.id.." / "..LibQuestieDB.Quest.Get(q.id,"name").." / "..q.pickup)
end
for _,id in ipairs({5722,5723,5724,5725,5728,5761})do assert(seen[id],"Missing RFC quest "..id)end
assert(#results.quests==6,"Unexpected RFC destination count")
assert(not seen[5726],"Outdoor prerequisite counted as a dungeon objective")
local prep={};for _,q in ipairs(results.preparation)do prep[q.id]=true;print("PREP "..q.id.." / "..LibQuestieDB.Quest.Get(q.id,"name"))end
assert(prep[5726] and prep[5727],"Missing Hidden Enemies preparation chain")
assert(#T.AreaPlanner:Destinations("RFC")==1,"RFC destination alias")
print("INSTALLED DATA PASSED: "..results.examined.." quests checked in "..batches.." batches; "..#results.quests.." RFC quests, "..#results.preparation.." earlier steps.")
for _,side in ipairs({"Horde","Alliance"}) do
    local selected
    T.AreaPlanner:Scan(2437,function(plan,err)assert(plan,err);selected=plan end,side)
    while #jobs>0 do local j=table.remove(jobs,1);if not j.cancelled then j.fn()end end
    assert(selected and #selected.quests==(side=="Horde" and 6 or 0))
    assert(#selected.preparation==(side=="Horde" and 2 or 0))
    print(side.." only / "..#selected.quests.." RFC quests / "..#selected.preparation.." earlier steps")
end
assert(T.Factions:Gear(60)=="Alliance","Layered Tunic reward")
assert(T.Factions:Gear(85)=="Horde","Dirty Leather Vest vendors")
assert(T.Factions:Gear(45)=="Shared","Squire's Shirt drop")
assert(T.Factions:Gear(25)=="Unknown","Worn Shortsword without recorded sources")
print("INSTALLED FACTION DATA PASSED: quest rewards, vendors, drops, missing sources and faction-specific plans.")

-- Inspect real source links before quality filtering. Simulate only the client
-- query and keep it below the inclusion threshold for every candidate.
T.Registry:RegisterModule({id="atlas"})
T.RenderKnowledge=function()end
C_Item={GetItemInfo=function(id)return "Item "..id,"item:"..id,2 end}
local D=T.DungeonLoot
local dirs=D:Directory()
assert(#dirs==28 and #D:Directory("RFC")==1 and D:Canonical(10001)==2017 and D:Canonical(10022)==2557)
local job=D:Start(2437)
while #jobs>0 do
    local j=table.remove(jobs,1)
    if not j.cancelled then j.fn() end
    assert(job.tick<2000,"Loot index did not complete")
end
assert(job.done and not job.error and #job.items==0,job.error)
local function linked(area,id,kind,source)
    local item=D.index[area][id]
    if item then for ref in pairs(item.sources) do
        if ref.kind==kind and ref.id==source then return true end
    end end
    error("Missing "..area.." item "..id.." from "..kind.." "..source)
end
linked(2437,14145,"npc",11520) -- Cursed Felblade / Taragaman
linked(1581,5191,"npc",639) -- Cruel Barb / VanCleef
linked(1581,2041,"quest",166) -- Tunic of Westfall / The Defias Brotherhood
linked(16667,280009,"npc",253201) -- Titanosaur
linked(16667,287037,"npc",253215) -- Shaper's Robe
linked(16667,279910,"quest",95925)
linked(16667,279910,"quest",95926)
local count,reported=0,0
for _,d in ipairs(dirs) do
    local drops,rewards=0,0
    for _,entry in pairs(D.index[d.id]) do
        if #entry.drops>0 then drops=drops+1 end
        if #entry.rewards>0 then rewards=rewards+1 end
        for _,kind in pairs(entry.sources) do if kind=="reported" then reported=reported+1 end end
        count=count+1
    end
    assert(drops>0 and rewards>0,d.title.." lacks a source type")
    if d.id==16667 then assert(rewards>=11,"Shaper's Terrace reward choices") end
end
assert(reported>0,"Supplemental drop links missing")
print("INSTALLED DUNGEON DATA PASSED: "..#dirs.." groups with both sources, "..count.." dungeon-item pairs before quality filtering.")
`,'assertions');
console.log('Read-only baked-data check; live API behavior and dynamic corrections are not validated.');
