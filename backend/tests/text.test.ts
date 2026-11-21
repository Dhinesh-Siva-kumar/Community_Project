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
