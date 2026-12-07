// Build-time i18n transform (v2.33).
// Wraps every Chinese UI string in L(...) so the game can switch language at runtime:
//   'Chinese literal'            -> L('Chinese literal')
//   `...${x} Chinese text ${y}`  -> `...${x} ${L("Chinese text")} ${y}`
// Object keys, non-computed member names, tagged templates and comments are left alone.
// usage: node i18n_tx.js <in> <out> <keys.json> [module]
const fs = require('fs');
const acorn = (() => { try { return require('acorn'); } catch (e) { return require(process.env.ACORN || '/opt/npm-tools/node_modules/acorn'); } })();
const [, , IN, OUT, KEYS, MOD] = process.argv;
const src = fs.readFileSync(IN, 'utf8');
const CJK = /[㐀-鿿豈-﫿]/;
const STOP = new Set(['<', '>', '"', '`', '$', '{', '}', '\n', '\\', '\'']);
const ast = acorn.parse(src, { ecmaVersion: 'latest', sourceType: MOD ? 'module' : 'script', allowHashBang: true });
const edits = [], keys = new Set();

function walk(node, parent, key) {
  if (!node || typeof node.type !== 'string') return;
  if (node.type === 'Literal' && typeof node.value === 'string' && CJK.test(node.value)) {
    const isKey = parent && ((parent.type === 'Property' && key === 'key' && !parent.computed) || (parent.type === 'MemberExpression' && key === 'property' && !parent.computed) || parent.type === 'ImportDeclaration' || parent.type === 'ExportNamedDeclaration');
    if (!isKey) { edits.push([node.start, node.end, '__L(' + JSON.stringify(node.value) + ')']); keys.add(node.value); }
  }
  if (node.type === 'TemplateLiteral' && !(parent && parent.type === 'TaggedTemplateExpression')) {
    for (const q of node.quasis) {
      const raw = q.value.raw; if (!CJK.test(raw)) continue;
      let out = '', i = 0;
      while (i < raw.length) {
        if (CJK.test(raw[i])) {
          let j = i; while (j < raw.length && !STOP.has(raw[j])) j++;
          let run = raw.slice(i, j), tail = run.match(/\s+$/); if (tail) { run = run.slice(0, run.length - tail[0].length); j -= tail[0].length; }
          out += '${__L(' + JSON.stringify(run) + ')}'; keys.add(run); i = j;
        } else { out += raw[i]; i++; }
      }
      edits.push([q.start, q.end, out]);
    }
  }
  for (const k in node) {
    if (k === 'type' || k === 'start' || k === 'end' || k === 'loc') continue;
    const v = node[k];
    if (Array.isArray(v)) v.forEach(c => walk(c, node, k)); else if (v && typeof v.type === 'string') walk(v, node, k);
  }
}
walk(ast, null, null);
edits.sort((a, b) => b[0] - a[0]);
let out = src; for (const [s, e, t] of edits) out = out.slice(0, s) + t + out.slice(e);
fs.writeFileSync(OUT, out);
let all = []; try { all = JSON.parse(fs.readFileSync(KEYS, 'utf8')); } catch (_) {}
fs.writeFileSync(KEYS, JSON.stringify([...new Set([...all, ...keys])], null, 0));
console.log(IN, 'edits', edits.length, 'keys', keys.size);
