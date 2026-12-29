import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '../../..');
const etsRoot = path.resolve(__dirname, '../entry/src/main/ets');
const require = createRequire(import.meta.url);
const ts = require(path.join(repoRoot, 'node_modules/typescript'));

const moduleCache = new Map();

function loadEtsModule(relPath) {
  const fullPath = path.resolve(etsRoot, relPath);
  if (moduleCache.has(fullPath)) {
    return moduleCache.get(fullPath).exports;
  }
  const source = fs.readFileSync(fullPath, 'utf8');
  const transpiled = ts.transpileModule(source, {
    compilerOptions: {
      module: ts.ModuleKind.CommonJS,
      target: ts.ScriptTarget.ES2022,
      esModuleInterop: true,
    },
    fileName: fullPath,
  });

  const mod = { exports: {} };
  moduleCache.set(fullPath, mod);

  const localRequire = (specifier) => {
    if (specifier.startsWith('.')) {
      const baseDir = path.dirname(fullPath);
      const candidate = path.resolve(baseDir, specifier.endsWith('.ets') ? specifier : `${specifier}.ets`);
      return loadEtsModule(path.relative(etsRoot, candidate));
    }
    throw new Error(`Unexpected external import in pure logic test: ${specifier}`);
  };

  const fn = new vm.Script(
    `(function(exports, require, module, __filename, __dirname) {\n${transpiled.outputText}\n})`,
    { filename: fullPath }
  ).runInThisContext();

  fn(mod.exports, localRequire, mod, fullPath, path.dirname(fullPath));
  return mod.exports;
}

const viewport = loadEtsModule('model/Viewport.ets');
const formatters = loadEtsModule('model/Formatters.ets');
const { fileKindForName, transferFileKind } = loadEtsModule('model/file-kind.ets');
const editor = loadEtsModule('model/note-editor-bridge.ets');
const qrParser = loadEtsModule('model/QrParser.ets');
const socketProtocol = loadEtsModule('model/SocketProtocol.ets');
const themeTokens = loadEtsModule('theme/ThemeTokens.ets');

test('Viewport: compact phone layout (< 600vp)', () => {
  const layout = viewport.computeAdaptiveLayout(390, 844, 0, 0, 0, 0, false);
  assert.equal(layout.breakpoint, 'compact');
  assert.equal(layout.posture, 'flat');
  assert.equal(layout.showSidebar, false);
  assert.equal(layout.showRail, false);
  assert.equal(layout.showSplitDetail, false);
});

test('Viewport: foldable unfolded (medium) with vertical crease aligns divider to hinge', () => {
  const content = { left: 0, top: 0, width: 2220, height: 2400 };
  const creases = [{ left: 1095, top: 0, width: 30, height: 2400 }];
  const hinge = viewport.projectHinge(content, creases, 3);
  assert.equal(hinge.x, 365);
  assert.equal(hinge.width, 10);
  assert.equal(hinge.y, 0);

  const layout = viewport.computeAdaptiveLayout(740, 800, hinge.x, hinge.y, hinge.width, hinge.height, false);
  assert.equal(layout.breakpoint, 'medium');
  assert.equal(layout.posture, 'verticalFold');
  assert.equal(layout.showRail, true);
  assert.equal(layout.showSplitDetail, true);
  assert.equal(layout.sidebarWidth + layout.primaryWidth, hinge.x);
  assert.ok(layout.hingeGap >= 10);
});

test('Viewport: split-screen window on one side of crease ignores off-window hinge', () => {
  const content = { left: 1125, top: 0, width: 1095, height: 2400 };
  const creases = [{ left: 1095, top: 0, width: 30, height: 2400 }];
  const hinge = viewport.projectHinge(content, creases, 3);
  assert.equal(hinge.width, 0);
  assert.equal(hinge.x, 0);
});

test('Viewport: tablet large screen (>= 840vp) enables 3-column layout', () => {
  const layout = viewport.computeAdaptiveLayout(1200, 800, 0, 0, 0, 0, false);
  assert.equal(layout.breakpoint, 'expanded');
  assert.equal(layout.showSidebar, true);
  assert.equal(layout.showRail, false);
  assert.equal(layout.showSplitDetail, true);
  assert.equal(layout.sidebarWidth, viewport.SIDEBAR_WIDTH);
  assert.ok(layout.primaryWidth >= 320 && layout.primaryWidth <= 480);
});

test('Viewport: half-folded horizontal crease enters tabletop posture', () => {
  const layout = viewport.computeAdaptiveLayout(410, 840, 0, 415, 0, 12, true);
  assert.equal(layout.posture, 'tabletop');
  assert.equal(layout.topPaneHeight, 415);
  assert.equal(layout.horizontalHingeGap, 12);
});

test('QrParser: parses valid single and double encoded QR login URLs', () => {
  const payload = {
    accessToken: 'acc_123',
    refreshToken: 'ref_456',
    user: { id: 'u1', email: 'test@example.com', nickname: 'Tester' },
  };
  const single = `https://acornhop.aimo.plus/api/auth/qr-login?data=${encodeURIComponent(JSON.stringify(payload))}`;
  const parsed = qrParser.parseQrLoginData(single);
  assert.ok(parsed);
  assert.equal(parsed.serverUrl, 'https://acornhop.aimo.plus');
  assert.equal(parsed.tokens.accessToken, 'acc_123');
  assert.equal(parsed.tokens.user.email, 'test@example.com');

  const doubleEncoded = `http://192.168.9.10:3110/api/auth/qr-login?data=${encodeURIComponent(encodeURIComponent(JSON.stringify(payload)))}`;
  const parsedDouble = qrParser.parseQrLoginData(doubleEncoded);
  assert.ok(parsedDouble);
  assert.equal(parsedDouble.serverUrl, 'http://192.168.9.10:3110');
  assert.equal(parsedDouble.tokens.refreshToken, 'ref_456');

  assert.equal(qrParser.parseQrLoginData('not-a-url'), null);
  assert.equal(qrParser.parseQrLoginData('https://acornhop.aimo.plus/api/auth/qr-login?data=%7B%7D'), null);
});

test('Formatters: URL normalization, embed URL, UTF-8 byte length, and transfer filtering', () => {
  assert.equal(formatters.restoredServerUrl('https://zs.aimo.plus/'), 'https://acornhop.aimo.plus');
  assert.equal(formatters.restoredServerUrl('https://files.example.org/demo/'), 'https://files.example.org/demo');
  assert.equal(formatters.normalizeServerUrl('https://acornhop.aimo.plus///'), 'https://acornhop.aimo.plus');
  assert.equal(formatters.normalizeServerUrl('acornhop.aimo.plus'), 'https://acornhop.aimo.plus');
  assert.equal(formatters.toWebSocketUrl('https://acornhop.aimo.plus'), 'wss://acornhop.aimo.plus');
  assert.equal(formatters.toWebSocketUrl('http://localhost:3110'), 'ws://localhost:3110');

  assert.equal(formatters.utf8ByteLength('hello'), 5);
  assert.equal(formatters.utf8ByteLength('中文'), 6);
  assert.equal(formatters.utf8ByteLength('🚀'), 4);

  const embed = formatters.buildNoteEmbedUrl(
    'https://acornhop.aimo.plus/',
    'note-1',
    'tok+1',
    'u-1',
    '席铭',
    '折叠屏',
    12,
    15
  );
  assert.equal(
    embed,
    'https://acornhop.aimo.plus/#/notes/embed/note-1?access_token=tok%2B1&user_id=u-1&user_name=%E5%B8%AD%E9%93%AD&q=%E6%8A%98%E5%8F%A0%E5%B1%8F&start=12&end=15'
  );

  const nowMs = 1_750_000_000_000;
  const nowSec = Math.floor(nowMs / 1000);
  const transfers = [
    {
      id: 't1',
      createdAt: nowSec - 60,
      originalFileName: 'photo.png',
      items: [{ id: 'i1', type: 'file', name: 'photo.png', mimeType: 'image/png', size: 2048, storageType: 's3' }],
    },
    {
      id: 't2',
      createdAt: nowSec - 10 * 86400,
      originalFileName: 'untitled',
      items: [{ id: 'i2', type: 'text', name: null, mimeType: 'text/plain', size: 12, content: 'hello harmony', storageType: 'db' }],
    },
  ];
  assert.equal(formatters.filterTransfers(transfers, 'file', '', 'all', nowMs).length, 1);
  assert.equal(formatters.filterTransfers(transfers, 'text', 'harmony', 'all', nowMs).length, 1);
  assert.equal(formatters.filterTransfers(transfers, 'all', '', 'today', nowMs).length, 1);
  assert.equal(formatters.filterTransfers(transfers, 'all', '', 'week', nowMs).length, 1);
  assert.equal(formatters.filterTransfers(transfers, 'all', '', 'month', nowMs).length, 2);
});

test('Note editor: only back from the embedded toolbar closes the native detail', () => {
  let backs = 0;
  const bridge = new editor.NoteEditorBridge(() => {
    backs += 1;
  });
  assert.equal(editor.EDITOR_BRIDGE_NAME, 'ReactNativeWebView');
  for (const message of ['malformed', 'null', '{"type":"ready"}', '{"type":"other"}']) {
    bridge.postMessage(message);
  }
  assert.equal(backs, 0);
  bridge.postMessage(JSON.stringify({ type: 'back' }));
  assert.equal(backs, 1);

  const rule = { scheme: 'https', host: 'example.org', port: '8443', path: '/zen' };
  assert.deepEqual(JSON.parse(editor.editorPermission(rule)), {
    javascriptProxyPermission: { urlPermissionList: [rule] },
  });
});

test('Note editor: theme and full-text match survive the jump from search', () => {
  const path = formatters.buildNoteEmbedUrl(
    'https://example.org/zen/', 'a/b', 'sample', 'u1', 'Test', ' 文本 & 照片 ', 0, 7, 'dark'
  );
  const [route, query] = path.split('?');
  assert.equal(route, 'https://example.org/zen/#/notes/embed/a%2Fb');
  const params = new URLSearchParams(query);
  assert.equal(params.get('theme'), 'dark');
  assert.equal(params.get('q'), '文本 & 照片');
  assert.equal(params.get('start'), '0');
  assert.equal(params.get('end'), '7');
});

test('File icons: use the last extension consistently for uploads and generic transfers', () => {
  const cases = {
    '图像.HEIC': 'image', '剪辑.MOV': 'video', '录音.m4a': 'audio', '评审.v2.PDF ': 'pdf',
    '方案.docx': 'document', '预算.XLSX': 'spreadsheet', '统计.csv': 'spreadsheet', '周会.ppt': 'presentation',
    'readme.txt': 'text', 'notes.md': 'markdown', 'debug.log': 'log', 'Index.ets': 'code', 'app.json5': 'code',
    'page.htm': 'html', 'data.xml': 'xml', '原型.fig': 'design', '书.epub': 'ebook', '名片.vcf': 'contact',
    '收件.eml': 'mail', '附件.zip': 'zip', '备份.7Z': '7z', '书稿.rar': 'rar', '源代码.tar.gz': 'archive',
    '应用.hap': 'package', 'app.apk': 'package', 'data.unknown': 'unknown', 'README': 'unknown',
    '.ts': 'unknown', 'no-suffix.': 'unknown',
  };
  for (const [name, kind] of Object.entries(cases)) {
    assert.equal(fileKindForName(name), kind, name);
    assert.equal(transferFileKind({ items: [{ name, mimeType: 'application/octet-stream' }] }), kind, name);
  }
});

test('File icons: handle MIME parameters and incomplete transfer records', () => {
  for (const [mimeType, kind] of [
    [' IMAGE/JPEG ', 'image'], ['video/webm', 'video'], ['audio/opus', 'audio'],
    ['application/pdf', 'pdf'], ['text/plain; charset=utf-8', 'text'], ['text/csv', 'spreadsheet'],
    ['application/json', 'code'], ['application/x-7z-compressed', '7z'],
    ['application/vnd.openxmlformats-officedocument.presentationml.presentation', 'presentation'],
  ]) {
    assert.equal(transferFileKind({ items: [{ name: null, mimeType }] }), kind, mimeType);
    assert.equal(transferFileKind({ contentType: mimeType }), kind, mimeType);
  }
  assert.equal(transferFileKind({ originalFileName: '报表.xls', items: [{ name: null }] }), 'spreadsheet');
  assert.equal(transferFileKind({ items: [{ mimeType: 'application/octet-stream' }], contentType: 'audio/wav' }), 'audio');
  assert.equal(transferFileKind({ items: [{ name: '笔记.md', mimeType: 'text/plain' }] }), 'markdown');
  assert.equal(transferFileKind({ items: [{ name: 'app.hap', mimeType: 'application/zip' }] }), 'package');
  assert.equal(transferFileKind({ items: [] }), 'unknown');
});

test('Transfers: history pagination and other filters do not count as newly received files', () => {
  const file = (id) => ({ id, items: [{ type: 'file' }] });
  const text = { id: 't', items: [{ type: 'text' }] };
  const history = [file('older'), file('last'), text];
  const files = (rows) => formatters.filterTransfers(rows, 'file', '');
  assert.equal(formatters.countNewTransfers(files(history), ''), 0);
  assert.equal(formatters.countNewTransfers(files(history), 'last'), 0);
  assert.equal(formatters.countNewTransfers(files(history), 'deleted'), 0);
  const appended = [...history, file('next'), file('newest')];
  assert.equal(formatters.countNewTransfers(files(appended), 'last'), 2);
  assert.equal(formatters.countNewTransfers([], 'last'), 0);
});

test('Relative time: same Chinese units in the list and preview', () => {
  const now = 1_750_000_000;
  assert.equal(formatters.formatRelativeTime(now, now * 1000), '刚刚');
  assert.equal(formatters.formatRelativeTime(now - 60, now * 1000), '1分钟前');
  assert.equal(formatters.formatRelativeTime(now - 7200, now * 1000), '2小时前');
  assert.equal(formatters.formatRelativeTime(now - 86400, now * 1000), '1天前');
});

test('SocketProtocol: Engine.IO v4 and Socket.IO v4 encoding and decoding', () => {
  assert.equal(
    socketProtocol.buildSocketIoWebSocketUrl('https://acornhop.aimo.plus/'),
    'wss://acornhop.aimo.plus/socket.io/?EIO=4&transport=websocket'
  );
  assert.equal(socketProtocol.encodeEnginePong(), '3');
  assert.equal(socketProtocol.encodeSocketConnect('jwt_abc'), '40{"token":"jwt_abc"}');
  assert.equal(
    socketProtocol.encodeSocketEvent('device:heartbeat'),
    '42["device:heartbeat"]'
  );
  assert.equal(
    socketProtocol.encodeSocketEvent('device:register', { deviceId: 'harmony-1' }),
    '42["device:register",{"deviceId":"harmony-1"}]'
  );

  const openPkt = socketProtocol.decodeSocketPacket('0{"sid":"abc","pingInterval":25000,"pingTimeout":20000}');
  assert.equal(openPkt.kind, 'eio_open');
  assert.equal(openPkt.open.sid, 'abc');

  assert.equal(socketProtocol.decodeSocketPacket('2').kind, 'eio_ping');
  assert.equal(socketProtocol.decodeSocketPacket('40{"sid":"s1"}').kind, 'sio_connect');
  assert.equal(socketProtocol.decodeSocketPacket('44{"message":"invalid token"}').kind, 'sio_connect_error');

  const evtPkt = socketProtocol.decodeSocketPacket('42["transfer:new",{"session":{"id":"s99"}}]');
  assert.equal(evtPkt.kind, 'sio_event');
  assert.equal(evtPkt.eventName, 'transfer:new');
  assert.deepEqual(JSON.parse(evtPkt.payloadJson), { session: { id: 's99' } });
});

test('ThemeTokens: resolves light, dark, and system theme preferences', () => {
  assert.equal(themeTokens.resolveThemeMode('system', false), 'light');
  assert.equal(themeTokens.resolveThemeMode('system', true), 'dark');
  assert.equal(themeTokens.resolveThemeMode('dark', false), 'dark');
  assert.equal(themeTokens.resolvePalette('light', true).bgPrimary, '#F8F7F2');
  assert.equal(themeTokens.resolvePalette('dark', false).bgPrimary, '#101010');
  assert.equal(themeTokens.resolvePalette('light', false).accent, '#17634F');
  assert.equal(themeTokens.resolvePalette('system', true).onAccent, '#161616');
});

test('Login uses a mint fill with dark ink, independently of link colors', () => {
  const light = themeTokens.resolvePalette('light', true);
  assert.equal(light.authPrimary, '#A4EECB');
  assert.equal(light.onAuthPrimary, '#152D24');
  assert.notEqual(light.authPrimary, light.accent);
});

test('Dark mode keeps the launch screen and app surfaces neutral', () => {
  const dark = themeTokens.resolvePalette('system', true);
  const launch = JSON.parse(fs.readFileSync(path.resolve(etsRoot, '../resources/dark/element/color.json'), 'utf8'));
  assert.equal(launch.color.find(item => item.name === 'start_window_background').value, dark.bgPrimary);
  for (const color of [dark.bgPrimary, dark.bgAuth, dark.bgSurface, dark.bgElevated, dark.segmentTrack,
    dark.borderDefault, dark.borderSubtle, dark.authPrimary, dark.authSecondary, dark.textPrimary]) {
    assert.match(color, /^#([0-9a-f]{2})\1\1$/i);
  }
});
