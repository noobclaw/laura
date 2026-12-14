// Assemble a local file:// client, including the font and Three.js licenses.
const fs = require('node:fs');
const path = require('node:path');
const src = path.resolve(__dirname, '../web');
const dst = path.join(__dirname, 'app');
const roots = ['index.html', 'css', 'src', 'data', 'maps', 'fonts', 'vendor'];
const skip = new Set(['city_pack.js', 'world_packs.js', 'tools', 'tests', 'node_modules', 'package.json', 'package-lock.json', 'progress.md', '.DS_Store']);
function runtime(file) {
  const name = path.basename(file);
  if (skip.has(name) || name.startsWith('.')) return false;
  const stat = fs.lstatSync(file);
  return stat.isDirectory() || (stat.isFile() && /\.(html|css|js|json|webp|otf|txt)$/i.test(name));
}
for (const name of roots) fs.accessSync(path.join(src, name));
fs.rmSync(dst, { recursive: true, force: true });
fs.mkdirSync(dst);
for (const name of roots) {
  fs.cpSync(path.join(src, name), path.join(dst, name), { recursive: true, filter: runtime });
}
console.log('copied web build to', dst);
fs.mkdirSync(path.join(dst,'assets'),{recursive:true});
fs.copyFileSync(path.join(src,'assets/ATTRIBUTION.md'),path.join(dst,'assets/ATTRIBUTION.md'));
const credits='assets/cartoon_city/ATTRIBUTION.md';
fs.mkdirSync(path.dirname(path.join(dst,credits)),{recursive:true});
fs.copyFileSync(path.join(src,credits),path.join(dst,credits));
// Preserve the ESM boundary inside the CommonJS desktop shell.
const server=path.join(dst,'server');
fs.mkdirSync(server);
fs.copyFileSync(path.join(src,'data/rules.json'),path.join(dst,'data/rules.json'));
fs.writeFileSync(path.join(server,'package.json'),JSON.stringify({type:'module'}));
for(const name of ['room-server.js','lan.js','server.js']){
  fs.copyFileSync(path.resolve(__dirname,'../server',name),path.join(server,name));
}
