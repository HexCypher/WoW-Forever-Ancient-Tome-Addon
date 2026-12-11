const fs=require('node:fs');
let html=fs.readFileSync('work/preview-template.html','utf8');
for(const [tag,file] of [['OPEN_DATA','OpenBook'],['COVER_DATA','Cover']])html=html.replace(tag,'data:image/png;base64,'+fs.readFileSync('outputs/Artwork/'+file+'.png').toString('base64'));
html=html.replace('CHAPTER_DATA',fs.readFileSync('work/content.json','utf8'));
fs.writeFileSync('outputs/Grimoire-Preview.html',html);
console.log('Built standalone offline preview.');
