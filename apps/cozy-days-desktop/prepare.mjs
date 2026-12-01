import { cp, mkdir, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root = path.dirname(fileURLToPath(import.meta.url));
const source = path.resolve(root, '../cozy-days');
const game = path.join(root, 'game');
await rm(game, { recursive: true, force: true });
await mkdir(game, { recursive: true });
for (const name of ['src','examples','data','presentation','web','third-party','index.html','package.json','pnpm-lock.yaml','pnpm-workspace.yaml','THIRD_PARTY_NOTICES.txt','icon.png']) {
  await cp(path.join(source, name), path.join(game, name), {recursive: true});
}
await cp(path.join(root,'overlay'), game, {recursive: true});
// pnpm is a .cmd shim on Windows, which execFileSync cannot start without a shell.
execFileSync('pnpm', ['install','--frozen-lockfile','--ignore-scripts'], {cwd: game, stdio:'inherit', shell: process.platform === 'win32'});
execFileSync(process.execPath, ['web/build.mjs'], {cwd: game, stdio:'inherit'});
