// node work/build-reported-drops.cjs [--check] [path/to/shared.json | --fetch]
// Without a path or --fetch, read work/reference/shared.json. The network
// option fetches the pinned snapshot in memory and never runs upstream code.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const pin = '4034df275d89d775b227ca96c16a8186f7e01f5a';
const sha256 = '63ed63e5b00551f94dfbe392fed8efed9195c40a8b7407ce62642df80e2d8f67';
const url = 'https://raw.githubusercontent.com/valcheffnet/DropTables/' + pin + '/data/shared.json';
const target = path.resolve(__dirname, '../outputs/AncientTome');

function validID(value) {
    return /^[1-9][0-9]*$/.test(value) && Number(value) <= 2147483647;
}
function links(mobs) {
    const result = new Map();
    for (const [npc, mob] of Object.entries(mobs)) {
        if (!validID(npc)) continue;
        const items = new Set();
        // Only corpse loot. Do not combine skins or carry any player's metadata.
        for (const bucket of Object.values(mob?.buckets ?? {})) {
            for (const [item, counts] of Object.entries(bucket?.items ?? {})) {
                if (validID(item) && Number.isSafeInteger(counts?.drops) && counts.drops > 0)
                    items.add(Number(item));
            }
        }
        if (items.size) result.set(Number(npc), [...items].sort((a,b) => a-b));
    }
    return [...result].sort(([a],[b]) => a-b);
}

function license(data) {
    const lines = [
        'ANCIENT TOME  /  REPORTED DROPS',
        '',
        'Data/ReportedDrops.lua is adapted from the shared Forever Drop Tables dataset.',
        data.attribution,
        '',
        'The source data and this adapted data file are licensed under Creative Commons',
        'Attribution-ShareAlike 4.0 International (CC BY-SA 4.0).',
        'https://creativecommons.org/licenses/by-sa/4.0/',
        'https://github.com/valcheffnet/DropTables/blob/' + pin + '/LICENSE-DATA',
        '',
        'Source snapshot',
        url,
        'SHA-256 ' + sha256,
        'Newest source counts ' + new Date(data.built * 1000).toISOString(),
        '',
        'Changes by Ancient Tome',
        'Combined group sizes and retained each distinct numeric NPC and item pair',
        'with a positive reported drop count. Removed skinning results, quantities,',
        'rates, names, locations and contributor identifiers. Sorted the remaining',
        'IDs and converted them to a Lua table. No quality or dungeon filters are',
        'applied in this data file. These reports may include errors or omissions.',
        '',
        'Original import credits and notices'
    ];
    for (const source of data.imports) {
        for (const field of ['name','url','copyright','license','notice']) {
            assert.equal(typeof source[field], 'string');
            assert(source[field].length > 0);
        }
        lines.push('', source.name, source.url, source.copyright, source.license, '', source.notice);
    }
    return lines.join('\n') + '\n';
}

async function main() {
    const check = process.argv.includes('--check');
    const args = process.argv.slice(2).filter(arg => arg !== '--check');
    assert(args.length <= 1, 'Supply only one input file or --fetch');
    let raw;
    if (args[0] === '--fetch') {
        const response = await fetch(url, {signal: AbortSignal.timeout(60000)});
        assert(response.ok, 'Snapshot download failed with HTTP ' + response.status);
        raw = Buffer.from(await response.arrayBuffer());
    } else {
        raw = fs.readFileSync(args[0] || path.join(__dirname, 'reference/shared.json'));
    }
    assert.equal(crypto.createHash('sha256').update(raw).digest('hex'), sha256, 'Unexpected snapshot');
    const data = JSON.parse(raw);
    assert.equal(data.license, 'CC-BY-SA-4.0');
    assert.equal(data.attribution, 'Forever Drop Tables contributors, https://github.com/valcheffnet/DropTables');
    assert.deepEqual(data.imports.map(source => source.id), ['blackthornes-mit','eglink','everloot']);
    const rows = links(data.mobs);
    const pairs = rows.reduce((n, [,items]) => n + items.length, 0);
    const lua = [
        '-- Player-reported loot adapted from Forever Drop Tables contributors.',
        '-- https://github.com/valcheffnet/DropTables',
        '-- CC BY-SA 4.0. See REPORTED-DROPS-LICENSE.txt for changes and credits.',
        'local _, T = ...',
        'T.ReportedDrops = {',
        ...rows.map(([npc,items]) => '    [' + npc + ']={' + items.join(',') + '},'),
        '}', ''
    ].join('\n');
    for (const [name, text] of [['Data/ReportedDrops.lua', lua], ['REPORTED-DROPS-LICENSE.txt', license(data)]]) {
        const file = path.join(target, name);
        if (check) assert(fs.readFileSync(file,'utf8').replace(/\r\n/g,'\n') === text, 'Out of date ' + name);
        else fs.writeFileSync(file, text);
    }
    console.log((check ? 'Verified ' : 'Wrote ') + pairs + ' reported drop pairs from ' + rows.length + ' NPCs and their credits.');
}
main().catch(error => { console.error(error); process.exitCode = 1; });
