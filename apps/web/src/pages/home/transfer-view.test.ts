import assert from 'node:assert/strict';
import test from 'node:test';
import type { TransferSession } from '@zen-send/shared';
import { webDeviceId } from '../../lib/web-device-id';
import { filterTransfers, sortTransfers, toggleTransfer, transferLabel } from './transfer-view';

function row(name: string, size = 1, content?: string): TransferSession {
  return {
    id: name,
    userId: 'user',
    sourceDeviceId: 'phone',
    targetDeviceId: null,
    status: 'completed',
    s3Bucket: '',
    s3Key: '',
    originalFileName: name,
    totalSize: size,
    chunkCount: 0,
    receivedChunks: 0,
    contentType: 'application/octet-stream',
    ttlExpiresAt: 0,
    createdAt: 1,
    items: [
      {
        id: name,
        sessionId: name,
        type: content === undefined ? 'file' : 'text',
        name,
        mimeType: null,
        size,
        content,
        storageType: content === undefined ? 's3' : 'db',
        createdAt: 1,
      },
    ],
  };
}

test('file filter includes photos and named inline files, and excludes plain messages', () => {
  const photo = row('photo.JPG');
  const message = row('text.txt', 12, '晚点看一下');
  const markdown = row('周报.md', 15, '发布 AcornHop');
  const all = [photo, message, markdown];
  assert.equal(transferLabel(message), '晚点看一下');
  assert.equal(transferLabel(markdown), '周报.md');
  assert.deepEqual(filterTransfers(all, 'image', 'all', ''), [photo]);
  assert.deepEqual(filterTransfers(all, 'file', 'all', ''), [photo, markdown]);
  assert.deepEqual(filterTransfers(all, 'text', 'all', ''), [message, markdown]);
  assert.deepEqual(filterTransfers(all, 'file', 'all', ' PHOTO.jpg '), [photo]);
  assert.deepEqual(filterTransfers(all, 'all', 'all', '  ACORNHop  '), [markdown]);
  assert.deepEqual(filterTransfers(all, 'image', 'all', '周报'), []);
});

test('date filters count local calendar days including today and handle seconds and milliseconds', () => {
  const now = new Date(2026, 2, 11, 22);
  const all = [30, 29, 7, 6, 1, 0].map((days) => {
    const midnight = new Date(2026, 2, 11 - days);
    return { ...row(String(days)), createdAt: midnight.getTime() / (days % 2 ? 1 : 1000) };
  });
  assert.deepEqual(filterTransfers(all, 'all', 'today', '', now), all.slice(-1));
  assert.deepEqual(filterTransfers(all, 'all', 'week', '', now), all.slice(-3));
  assert.deepEqual(filterTransfers(all, 'all', 'month', '', now), all.slice(-5));
});

test('numeric name, size and time sorting leave the pagination cursor unchanged', () => {
  const one = row('图1.png', 2);
  const two = row('图2.png', 3);
  const ten = row('图10.png', 1);
  const records = [ten, one, two];
  assert.deepEqual(sortTransfers(records, { key: 'name', descending: false }), [one, two, ten]);
  assert.deepEqual(sortTransfers(records, { key: 'size', descending: true }), [two, one, ten]);
  assert.deepEqual(sortTransfers(records, { key: 'date', descending: true }), [two, one, ten]);
  assert.deepEqual(records, [ten, one, two]);
});

test('shift selection follows visible order in both directions, including after a filter change', () => {
  const items = ['c', 'a', 'd', 'b'].map((name) => row(name));
  const selected = new Set(['d']);
  const range = toggleTransfer(items, selected, 'c', 'd');
  assert.deepEqual(range, new Set(['c', 'a', 'd']));
  assert.deepEqual(toggleTransfer(items, range, 'a', 'c'), new Set(['d']));
  assert.deepEqual(toggleTransfer(items, selected, 'b', 'missing'), new Set(['d', 'b']));
  assert.deepEqual(selected, new Set(['d']));
});

test('web device identifiers fit the server device and transfer columns', () => {
  const uuid = 'c27d16fc-9f48-433e-a0c7-e7fbd4c029b9';
  assert.match(webDeviceId(uuid), /^web-[0-9a-f]{20}$/);
  assert.equal(webDeviceId(uuid), webDeviceId(uuid));
  assert.notEqual(webDeviceId(uuid), webDeviceId(uuid.slice(0, -1) + '0'));
});
