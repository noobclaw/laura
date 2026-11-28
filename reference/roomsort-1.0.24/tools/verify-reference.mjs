// Codex integrity checker. Reads local reference material only.
import { readFile,writeFile } from 'node:fs/promises';
import { gunzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import assert from 'node:assert/strict';
const root=new URL('../',import.meta.url),manifest=JSON.parse(await readFile(new URL('provenance.json',root))),hash=x=>createHash('sha256').update(x).digest('hex');
let json=0,exact=0;
for(const entry of manifest.files){let bytes=await readFile(new URL(entry.stored,root));if(entry.gzip)bytes=gunzipSync(bytes);assert.equal(hash(bytes),entry.sha256,entry.stored);if(entry.apkPath.endsWith('.json')){JSON.parse(bytes);json++;}if(entry.matchesApk){assert.equal(entry.sha256,entry.apkSha256);exact++;}}
const index=JSON.parse(await readFile(new URL('derived/levels-index.json',root)));assert.equal(index.count,160);
let items=0,requests=0;const geometryUnresolved=[];
for(const entry of index.levels){let bytes=await readFile(new URL('derived/'+entry.file,root));if(entry.file.endsWith('.gz'))bytes=gunzipSync(bytes);const p=JSON.parse(bytes);assert.equal(p.level.content.length,entry.items);assert.equal(p.level.order.length,entry.requests);items+=entry.items;requests+=entry.requests;if(p.geometryStatus==='unresolved')geometryUnresolved.push(entry.number);}
assert.equal(items,30805);assert.equal(requests,7501);assert.deepEqual(geometryUnresolved,[36]);
const result={checkedAt:new Date().toISOString(),importedFiles:manifest.files.length,hashVerified:manifest.files.length,matchingApkEntries:exact,redacted:manifest.redactedFiles,jsonParsed:json,levels:index.count,items,requests,geometryUnresolved,status:'passed with declared geometry gap',networkRequests:0};
await writeFile(new URL('verification.json',root),JSON.stringify(result,null,2));console.log(JSON.stringify(result));
