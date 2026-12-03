export async function readStage(number, reader = async url => {
  const response = await fetch(url);
  if (!response.ok) throw new Error('Stage data unavailable');
  return response.json();
}) {
  if (!Number.isInteger(number) || number < 1 || number > 160) throw new RangeError('Unknown stage');
  const payload = await reader(new URL(`../data/stage-${String(number).padStart(3,'0')}.json`, import.meta.url));
  // Slim packages (TapTap H5) store each distinct form once under data/f/<hash>.json and leave the hash in
  // the stage file; the full stage is rebuilt here, one fresh copy per form id, so callers see the same shape.
  const forms = payload?.forms;
  if (forms && Object.values(forms).some(value => typeof value === 'string')) {
    const hashes = [...new Set(Object.values(forms).filter(value => typeof value === 'string'))];
    const loaded = new Map(await Promise.all(hashes.map(async hash => {
      if (!/^[0-9a-f]{16,64}$/.test(hash)) throw new Error('Stage data unavailable');
      return [hash, await reader(new URL(`../data/f/${hash}.json`, import.meta.url))];
    })));
    for (const [id, value] of Object.entries(forms))
      if (typeof value === 'string') forms[id] = structuredClone(loaded.get(value));
  }
  return payload;
}
export async function readCatalog(reader = async url => (await fetch(url)).json()) {
  return reader(new URL('../data/catalog.json', import.meta.url));
}
