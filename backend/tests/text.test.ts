import test from 'node:test';
import assert from 'node:assert/strict';

import { truncateText } from '../src/common/text';

test('truncateText leaves short text alone and adds an ellipsis when it cuts', () => {
  assert.equal(truncateText('hello', 10), 'hello');
  assert.equal(truncateText('abcdefghij', 5, '...'), 'ab...');
});

test('truncateText never splits an emoji, whatever the limit', () => {
  const emojis = ['👨‍👩‍👧‍👦', '🏳️‍🌈', '👍🏽', '🇮🇳', '❤️'];
  for (const emoji of emojis) {
    const text = `ab${emoji}cd`;
    // The only results that keep whole characters.
    const valid = new Set(['', 'a', 'ab', `ab${emoji}`, `ab${emoji}c`, text]);
    for (let max = 0; max <= text.length; max++) {
      const out = truncateText(text, max);
      assert.ok(out.length <= max, `"${out}" must fit ${max}`);
      assert.ok(valid.has(out), `"${out}" (max ${max}) cuts ${emoji} in half`);
    }
  }
});

test('truncateText keeps the ellipsis inside the limit', () => {
  const text = `${'a'.repeat(118)}👍🏽`;
  const out = truncateText(text, 120, '...');
  assert.equal(out, `${'a'.repeat(117)}...`);
  assert.ok(out.length <= 120);
});

import { escapeHtml, slugify } from '../src/common/text';

test('escapeHtml escapes markup and quotes', () => {
  assert.equal(escapeHtml(`<a href="x">Tom & 'Jerry'</a>`), '&lt;a href=&quot;x&quot;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt;');
  assert.equal(escapeHtml('plain'), 'plain');
});

test('slugify makes a trimmed ascii slug capped at 80 chars', () => {
  assert.equal(slugify('  Hello, World!  '), 'hello-world');
  assert.equal(slugify('Tamil  Music & Dance'), 'tamil-music-dance');
  assert.equal(slugify('a'.repeat(120)).length, 80);
  assert.equal(slugify('!!!'), '');
});
