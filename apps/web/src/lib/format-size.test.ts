import assert from 'node:assert/strict';
import test from 'node:test';
import { formatSize } from './format-size';

test('formats file sizes using the divisor for the displayed unit', () => {
  assert.equal(formatSize(512), '512 B');
  assert.equal(formatSize(1024), '1.0 KB');
  assert.equal(formatSize(4 * 1024 ** 2), '4.0 MB');
  assert.equal(formatSize(1.5 * 1024 ** 3), '1.5 GB');
});
