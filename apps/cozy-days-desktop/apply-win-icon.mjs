import fs from 'node:fs';
import * as PE from 'pe-library';
import * as ResEdit from 'resedit';
const pkg = JSON.parse(fs.readFileSync(new URL('./package.json', import.meta.url), 'utf8'));
const exePath = process.argv[2] || 'dist/win-unpacked/Cozy Days.exe';
const exe = PE.NtExecutable.from(fs.readFileSync(exePath), {ignoreCert:true});
const resources = PE.NtExecutableResource.from(exe);
const groups = resources.entries.filter(e => e.type === 14);
if (!groups.length) throw new Error('Executable has no icon group');
const icon = ResEdit.Data.IconFile.from(fs.readFileSync('build-resources/icon.ico'));
for (const group of groups) ResEdit.Resource.IconGroupEntry.replaceIconsForResource(resources.entries, group.id, group.lang, icon.icons.map(item => item.data));

// signAndEditExecutable is off, so the exe still carries Electron's version strings.
// Replace them so Task Manager, file properties and crash reports say "Cozy Days".
const [major, minor, patch] = pkg.version.split('.').map(Number);
const infos = ResEdit.Resource.VersionInfo.fromEntries(resources.entries);
const info = infos[0] ?? ResEdit.Resource.VersionInfo.createEmpty();
const lang = info.getAllLanguagesForStringValues()[0] ?? {lang: 1033, codepage: 1200};
info.setFileVersion(major, minor, patch, 0, lang.lang);
info.setProductVersion(major, minor, patch, 0, lang.lang);
info.setStringValues(lang, {
  CompanyName: pkg.author,
  FileDescription: pkg.productName,
  ProductName: pkg.productName,
  InternalName: pkg.productName,
  OriginalFilename: 'Cozy Days.exe',
  LegalCopyright: pkg.build.copyright,
  FileVersion: pkg.version,
  ProductVersion: pkg.version
});
info.outputToResourceEntries(resources.entries);

resources.outputResource(exe);
fs.writeFileSync(exePath, Buffer.from(exe.generate()));
console.log(`Updated icon and version info (${pkg.version}): ${exePath}; sign executable after this step`);
