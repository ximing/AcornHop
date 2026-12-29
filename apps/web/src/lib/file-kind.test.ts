import assert from 'node:assert/strict';
import test from 'node:test';
import { fileKind, hasTextFileName } from './file-kind';

test('uses the same file categories as HarmonyOS, even for generic uploads', () => {
  const cases = {
    '季度.v3.PDF ': 'pdf',
    '笔记.docx': 'document',
    '支出.xlsx': 'spreadsheet',
    '报告.pptx': 'presentation',
    '照片.heic': 'image',
    '短片.MOV': 'video',
    '录音.m4a': 'audio',
    'readme.txt': 'text',
    'notes.md': 'markdown',
    'trace.log': 'log',
    'app.json5': 'code',
    'Index.ets': 'code',
    'index.html': 'html',
    'data.xml': 'xml',
    '界面.fig': 'design',
    '书.epub': 'ebook',
    '名片.vcf': 'contact',
    '邮件.eml': 'mail',
    '安装.hap': 'package',
    'app.apk': 'package',
    '资料.zip': 'zip',
    '备份.7Z': '7z',
    '数据.rar': 'rar',
    '源码.tar.gz': 'archive',
    README: 'unknown',
    '.ts': 'unknown',
    'file.': 'unknown',
    'data.bin': 'unknown',
  };
  for (const [name, kind] of Object.entries(cases)) {
    assert.equal(fileKind(name, 'application/octet-stream'), kind, name);
  }
  assert.equal(fileKind('app.hap', 'application/zip'), 'package');
  assert.equal(fileKind('笔记.md', 'text/plain'), 'markdown');
});

test('falls back to the item MIME type and then the transfer content type', () => {
  assert.equal(fileKind('截图', ' IMAGE/PNG '), 'image');
  assert.equal(fileKind('no_extension', 'Text/CSV; charset=UTF-8'), 'spreadsheet');
  assert.equal(fileKind('', 'application/json', 'text/plain'), 'code');
  assert.equal(fileKind('', 'application/octet-stream', 'audio/wav'), 'audio');
  assert.equal(fileKind('unknown.bin', null, 'application/pdf'), 'pdf');
  assert.equal(fileKind('', null), 'unknown');
});

test('distinguishes named inline files from text messages', () => {
  for (const name of [null, undefined, '', 'text.txt', 'untitled']) {
    assert.equal(hasTextFileName(name), false);
  }
  for (const name of ['笔记.md', 'app.json', 'readme.txt']) {
    assert.equal(hasTextFileName(name), true);
  }
});
