// Builds the emoji dataset shared by the web and mobile pickers.
//
//   cd tools && npm install && node build-emoji-data.mjs
//
// Output (identical file, committed): frontend/public/assets/emoji/emoji.json and
// mobile-app/assets/emoji/emoji.json. Shape:
//   { v: 1, groups: [ { id, emojis: [ { e, n, k?: [keywords], s?: [5 skin-tone variants] } ] } ] }
// Only emojis up to MAX_VERSION are included: newer ones render as an empty box on older phones.
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync, statSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const data = require('emojibase-data/en/data.json');
const messages = require('emojibase-data/en/messages.json');

const MAX_VERSION = 14;
const here = dirname(fileURLToPath(import.meta.url));
const OUTPUTS = [
  resolve(here, '../frontend/public/assets/emoji/emoji.json'),
  resolve(here, '../mobile-app/assets/emoji/emoji.json'),
];

// Emojibase group key -> our picker group. "component" (bare skin-tone swatches, hair pieces) is dropped.
const GROUP_OF = {
  'smileys-emotion': 'people',
  'people-body': 'people',
  'animals-nature': 'animals',
  'food-drink': 'food',
  'travel-places': 'travel',
  activities: 'activities',
  objects: 'objects',
  symbols: 'symbols',
  flags: 'flags',
};
const ORDER = ['people', 'animals', 'food', 'travel', 'activities', 'objects', 'symbols', 'flags'];
const keyOfGroup = new Map(messages.groups.map((g) => [g.order, g.key]));

const groups = new Map(ORDER.map((id) => [id, []]));
let skipped = 0;

for (const item of data) {
  const key = keyOfGroup.get(item.group);
  const id = key ? GROUP_OF[key] : undefined;
  // Entries without a group are the bare regional-indicator letters.
  if (!id || item.version > MAX_VERSION) { skipped++; continue; }

  const name = item.label.toLowerCase();
  const nameWords = new Set(name.split(/[\s:,]+/));
  const keywords = [...new Set((item.tags ?? []).map((t) => t.toLowerCase()))]
    .filter((t) => !nameWords.has(t))
    .slice(0, 16);

  const entry = { e: item.emoji, n: name };
  if (keywords.length) entry.k = keywords;

  // Uniform skin tones only (tone is a number); mixed-tone couples are left out to keep the file small.
  const tones = (item.skins ?? [])
    .filter((s) => typeof s.tone === 'number' && s.version <= MAX_VERSION)
    .sort((a, b) => a.tone - b.tone);
  if (tones.length === 5) entry.s = tones.map((s) => s.emoji);

  groups.get(id).push({ order: item.order ?? 0, entry });
}

const out = {
  v: 1,
  groups: ORDER.map((id) => ({
    id,
    emojis: groups.get(id).sort((a, b) => a.order - b.order).map((x) => x.entry),
  })),
};

// Sanity checks: a bad run must fail loudly rather than ship an empty picker.
const total = out.groups.reduce((n, g) => n + g.emojis.length, 0);
const all = out.groups.flatMap((g) => g.emojis.map((x) => x.e));
if (out.groups.some((g) => g.emojis.length === 0)) throw new Error('a group is empty');
if (total < 1500) throw new Error(`only ${total} emojis, expected 1,500+`);
if (new Set(all).size !== all.length) throw new Error('duplicate emojis');

const json = JSON.stringify(out);
for (const file of OUTPUTS) {
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, json);
}
console.log(`emojis: ${total} (skipped ${skipped})`);
for (const g of out.groups) console.log(`  ${g.id.padEnd(11)} ${g.emojis.length}`);
console.log(`with skin tones: ${out.groups.flatMap((g) => g.emojis).filter((x) => x.s).length}`);
console.log(`size: ${(statSync(OUTPUTS[0]).size / 1024).toFixed(0)} KB`);
