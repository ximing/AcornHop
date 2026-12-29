// Capture real ArkUI Previewer screenshots of AcornHop across phone, foldable, and tablet sizes.
// Uses an isolated temporary staging copy with synthetic demo data so production source stays clean.
// Usage:
//   node apps/harmony/scripts/preview.mjs          # capture all (login, transfers, notes)
//   node apps/harmony/scripts/preview.mjs login    # light and dark sign-in screens
//   node apps/harmony/scripts/preview.mjs notes    # capture notes previews only
//   node apps/harmony/scripts/preview.mjs transfers
//   node apps/harmony/scripts/preview.mjs empty    # first transfer on a narrow phone
import {
  cpSync,
  closeSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  openSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { createServer } from 'node:net';
import { execFileSync, spawn } from 'node:child_process';
import { homedir, tmpdir } from 'node:os';
import { setTimeout as pause } from 'node:timers/promises';

const root = resolve(import.meta.dirname, '..');
const outDir = join(root, 'docs');
mkdirSync(outDir, { recursive: true });
const groupFilter = process.argv[2] || 'all';

function locateCliRoot() {
  const candidates = [
    process.env.HARMONY_CLI_HOME,
    process.env.DEVECO_HOME,
    join(homedir(), 'harmony-cli-6/command-line-tools'),
    '/Applications/DevEco-Studio.app/Contents',
  ].filter(Boolean);
  for (const dir of candidates) {
    const bin = join(dir, 'sdk/default/openharmony/previewer/common/bin/Previewer');
    if (existsSync(bin)) {
      return dir;
    }
  }
  throw new Error('HarmonyOS Previewer binary not found');
}

const cliRoot = locateCliRoot();
const previewerBin = join(cliRoot, 'sdk/default/openharmony/previewer/common/bin/Previewer');

function createStagedProject(mode) {
  const staging = mkdtempSync(join(tmpdir(), `zensend-preview-${mode}-`));
  const appDir = join(staging, 'harmony');
  for (const rel of [
    'hvigor',
    'hvigorfile.ts',
    'oh-package.json5',
    'build-profile.json5',
    'scripts/build.sh',
    'AppScope',
    'entry/src',
    'entry/build-profile.json5',
    'entry/oh-package.json5',
    'entry/hvigorfile.ts',
  ]) {
    cpSync(join(root, rel), join(appDir, rel), { recursive: true });
  }

  const storePath = join(appDir, 'entry/src/main/ets/services/AppStore.ets');
  let storeSrc = readFileSync(storePath, 'utf8');
  const isDarkMode = mode.endsWith('-dark');
  const nowSec = Math.floor(Date.now() / 1000);

  if (mode.startsWith('login-')) {
    storeSrc = storeSrc.replace(
      'async init(context: common.Context): Promise<void> {',
      `async init(context: common.Context): Promise<void> {
    this.context = context;
    this.serverUrl = 'https://acornhop.aimo.plus';
    this.themePreference = '${isDarkMode ? 'dark' : 'light'}';
    this.isReady = true;
    this.emitChange();
    if (this.isReady) {
      return;
    }`
    );
  } else {
    const noteSearchSeed = mode === 'notes-search'
      ? `this.noteSearchQuery = '折叠屏';
    this.noteSearchHits = [
      {
        id: 'n1',
        title: '鸿蒙多端适配清单',
        updatedAt: ${nowSec - 300},
        titleMatch: false,
        matches: [{
          start: 18,
          end: 21,
          snippet: '折叠屏展开 600–839vp 切换 68vp 导航栏与双栏主从视图，检测竖向折痕自动避让。'
        }]
      },
      {
        id: 'n3',
        title: '搬栗鼠跨端协议核对',
        updatedAt: ${nowSec - 172800},
        titleMatch: false,
        matches: [{
          start: 42,
          end: 45,
          snippet: '在折叠屏切换展开与收起时保持当前编辑的笔记 ID 与草稿内容不丢失。'
        }]
      }
    ];`
      : '';

    const file = (id, name, size, age, mime = 'application/octet-stream') => JSON.stringify({
      id, userId: 'u1', sourceDeviceId: 'MacBook Pro', targetDeviceId: null, status: 'completed',
      s3Bucket: 'zen-send', s3Key: 'transfers/' + id, originalFileName: name, totalSize: size,
      chunkCount: 1, receivedChunks: 1, contentType: mime, ttlExpiresAt: nowSec + 86400 * 30,
      createdAt: nowSec - age,
      items: [{
        id: 'item-' + id, sessionId: id, type: 'file', name, mimeType: mime, size,
        storageType: 's3', createdAt: nowSec - age,
      }],
    });
    const seedCode = `async init(context: common.Context): Promise<void> {
    this.context = context;
    this.serverUrl = 'https://acornhop.aimo.plus';
    this.themePreference = '${isDarkMode ? 'dark' : 'light'}';
    this.accessToken = 'preview-token';
    this.refreshToken = 'preview-refresh';
    this.user = { id: 'u1', email: 'demo@zensend.app', nickname: '席铭' };
    this.socketConnected = true;
    this.devices = [
      { id: 'd1', name: 'Mate 80 Pro Max', type: 'harmony', isOnline: true },
      { id: 'd2', name: 'MatePad Pro 13.2', type: 'harmony', isOnline: true },
      { id: 'd3', name: 'MacBook Pro', type: 'desktop', isOnline: true }
    ];
    this.transfers = [
      ${file('tr-1', '产品评审.pdf', 4325376, 7200, 'application/pdf')},
      {
        id: 'tr-2',
        userId: 'u1',
        sourceDeviceId: 'MacBook Pro',
        targetDeviceId: null,
        status: 'completed',
        s3Bucket: '',
        s3Key: '',
        originalFileName: 'untitled',
        totalSize: 33,
        chunkCount: 0,
        receivedChunks: 0,
        contentType: 'text/plain',
        ttlExpiresAt: ${nowSec + 86400 * 30},
        createdAt: ${nowSec - 1800},
        items: [{
          id: 'it-2',
          sessionId: 'tr-2',
          type: 'text',
          name: null,
          mimeType: 'text/plain',
          size: 33,
          content: '周五三点看新版设计稿。',
          storageType: 'db',
          createdAt: ${nowSec - 1800}
        }]
      },
      ${file('tr-3', '首页设计.fig', 12845056, 1200)},
      ${file('tr-4', '版本排期.xlsx', 189440, 720, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')},
      ${file('tr-5', '会议录音.m4a', 6815744, 420, 'audio/mp4')},
      ${file('tr-6', '应用图标.zip', 1572864, 45, 'application/zip')}
    ];
    this.hasMoreTransfers = false;
    this.notes = [
      { id: 'n1', title: '鸿蒙多端适配清单', sortOrder: 1, updatedAt: ${nowSec - 180} },
      { id: 'n2', title: '周末出行装备备忘', sortOrder: 2, updatedAt: ${nowSec - 7200} },
      { id: 'n3', title: '搬栗鼠跨端协议核对', sortOrder: 3, updatedAt: ${nowSec - 172800} },
      { id: 'n4', title: '会议纪要 · 12 月版本规划', sortOrder: 4, updatedAt: ${nowSec - 432000} },
      { id: 'n5', title: '常用终端命令与排障速记', sortOrder: 5, updatedAt: ${nowSec - 950000} }
    ];
    ${mode === 'empty' ? 'this.transfers = [];' : ''}
    ${noteSearchSeed}
    this.isReady = true;
    this.emitChange();
    if (this.isReady) {
      return;
    }`;

    storeSrc = storeSrc.replace(
      'async init(context: common.Context): Promise<void> {',
      seedCode
    );
    // Keep preview notes & search hits intact when NotesWorkspace mounts
    storeSrc = storeSrc.replace(
      'async loadNotes(): Promise<void> {',
      `async loadNotes(): Promise<void> {
    if (this.notes.length > 0) {
      return;
    }`
    );
    storeSrc = storeSrc.replace(
      'private async runNoteSearch(query: string): Promise<void> {',
      `private async runNoteSearch(query: string): Promise<void> {
    if (query.length >= 0) {
      return;
    }`
    );
  }
  writeFileSync(storePath, storeSrc);

  const indexPath = join(appDir, 'entry/src/main/ets/pages/Index.ets');
  let indexSrc = readFileSync(indexPath, 'utf8');
  if (mode === 'main-light' || mode === 'main-dark') {
    indexSrc = indexSrc.replace(
      'void this.store.init(context);',
      `void this.store.init(context).then(() => {
      if (this.store.transfers.length > 0) {
        this.selectedTransfer = this.store.transfers[0];
      }
    });`
    );
  } else if (mode === 'notes-light' || mode === 'notes-dark' || mode === 'notes-search') {
    indexSrc = indexSrc.replace(
      "@State activeSection: AppSection = 'transfers';",
      "@State activeSection: AppSection = 'notes';"
    );
  }
  writeFileSync(indexPath, indexSrc);

  const buildLogPath = join(staging, 'build.log');
  const buildLog = openSync(buildLogPath, 'w');
  try {
    execFileSync('bash', ['scripts/build.sh'], {
      cwd: appDir,
      stdio: ['ignore', buildLog, buildLog],
    });
  } catch (err) {
    closeSync(buildLog);
    const tail = readFileSync(buildLogPath, 'utf8').slice(-3000);
    console.error(`Build failed for mode=${mode}:\n${tail}`);
    throw err;
  }
  closeSync(buildLog);
  return { staging, appDir };
}

async function captureFrame(appDir, staging, { name, width, height, dark, device, foldable }) {
  const w = String(width * 2);
  const h = String(height * 2);
  const base = join(appDir, 'entry/build/default/intermediates');
  const id = `zensend_${process.pid}_${name}`;
  const port = String(45200 + Math.floor(Math.random() * 3000));
  const pipePath = `/tmp/${id}_commandPipe`;

  const pipe = createServer((c) => {
    c.on('error', () => {});
    c.resume();
  });
  await new Promise((ok, fail) => {
    pipe.on('error', fail);
    pipe.listen(pipePath, ok);
  });

  const logFd = openSync(join(staging, `${name}.log`), 'w');
  const args = [
    '-refresh', 'full',
    '-j', join(base, 'loader_out/default/ets'),
    '-device', device,
    '-shape', 'rect',
    '-sd', '320',
    '-or', w, h,
    '-cr', w, h,
    '-n', 'entry',
    '-av', 'ACE_2_0',
    '-url', 'pages/Index',
    '-pages', 'main_pages',
    '-arp', join(base, 'res/default'),
    '-pm', 'Stage',
    '-hsp', join(cliRoot, 'sdk/default/hms/previewer'),
    '-ljPath', join(base, 'loader/default/loader.json'),
    '-l', 'zh_CN',
    '-cm', dark ? 'dark' : 'light',
    '-o', width > height ? 'landscape' : 'portrait',
    '-sm', 'dynamic',
    '-s', id,
    '-lws', port,
  ];
  if (foldable) {
    args.push('-foldable', 'true', '-foldStatus', 'unfold', '-fr', '720', h);
  }

  const engine = spawn(previewerBin, args, {
    cwd: dirname(previewerBin),
    stdio: ['ignore', logFd, logFd],
  });

  let ws;
  let image = null;
  let done = false;

  const connect = () => {
    if (done) return;
    ws = new WebSocket(`ws://127.0.0.1:${port}/`);
    ws.binaryType = 'arraybuffer';
    ws.onerror = () => {
      if (!done) setTimeout(connect, 150);
    };
    ws.onmessage = ({ data }) => {
      const raw = Buffer.from(data);
      const start = raw.indexOf(Buffer.from([0xff, 0xd8, 0xff]));
      const end = raw.lastIndexOf(Buffer.from([0xff, 0xd9]));
      if (start >= 0 && end > start) {
        image = raw.subarray(start, end + 2);
      }
    };
  };

  try {
    setTimeout(connect, 150);
    const deadline = Date.now() + 60000;
    while (!image && engine.exitCode === null && Date.now() < deadline) {
      await pause(80);
    }
    if (!image) {
      throw new Error(`Previewer produced no frame for ${name} (exit=${engine.exitCode})`);
    }
    await pause(1800);
    const dest = join(outDir, `${name}.jpg`);
    writeFileSync(dest, image);
    console.log(`Captured ${dest} (${image.length} bytes)`);
  } finally {
    done = true;
    try { ws?.close(); } catch {}
    try { engine.kill('SIGKILL'); } catch {}
    closeSync(logFd);
    pipe.close();
    try { rmSync(pipePath, { force: true }); } catch {}
  }
}

async function main() {
  if (groupFilter === 'all' || groupFilter === 'login') {
    for (const dark of [false, true]) {
      const loginStage = createStagedProject(dark ? 'login-dark' : 'login-light');
      try {
        await captureFrame(loginStage.appDir, loginStage.staging, {
          name: dark ? 'preview-login-phone-dark' : 'preview-login-phone',
          width: 390,
          height: 844,
          dark,
          device: 'phone',
          foldable: false,
        });
      } finally {
        rmSync(loginStage.staging, { recursive: true, force: true });
      }
    }
  }

  if (groupFilter === 'all' || groupFilter === 'transfers') {
    const mainLightStage = createStagedProject('main-light');
    try {
      await captureFrame(mainLightStage.appDir, mainLightStage.staging, {
        name: 'preview-phone-light',
        width: 390,
        height: 844,
        dark: false,
        device: 'phone',
        foldable: false,
      });
      await captureFrame(mainLightStage.appDir, mainLightStage.staging, {
        name: 'preview-fold-unfolded',
        width: 760,
        height: 800,
        dark: false,
        device: 'phone',
        foldable: true,
      });
      await captureFrame(mainLightStage.appDir, mainLightStage.staging, {
        name: 'preview-tablet-light',
        width: 1180,
        height: 820,
        dark: false,
        device: 'tablet',
        foldable: false,
      });
    } finally {
      rmSync(mainLightStage.staging, { recursive: true, force: true });
    }

    const mainDarkStage = createStagedProject('main-dark');
    try {
      await captureFrame(mainDarkStage.appDir, mainDarkStage.staging, {
        name: 'preview-phone-dark',
        width: 390,
        height: 844,
        dark: true,
        device: 'phone',
        foldable: false,
      });
      await captureFrame(mainDarkStage.appDir, mainDarkStage.staging, {
        name: 'preview-tablet-dark',
        width: 1180,
        height: 820,
        dark: true,
        device: 'tablet',
        foldable: false,
      });
    } finally {
      rmSync(mainDarkStage.staging, { recursive: true, force: true });
    }
  }

  if (['all', 'notes', 'notes-extra'].includes(groupFilter)) {
    const notesSearchStage = createStagedProject('notes-search');
    try {
      await captureFrame(notesSearchStage.appDir, notesSearchStage.staging, {
        name: 'preview-notes-search-phone',
        width: 390,
        height: 844,
        dark: false,
        device: 'phone',
        foldable: false,
      });
    } finally {
      rmSync(notesSearchStage.staging, { recursive: true, force: true });
    }

    const notesDarkStage = createStagedProject('notes-dark');
    try {
      await captureFrame(notesDarkStage.appDir, notesDarkStage.staging, {
        name: 'preview-notes-tablet-dark',
        width: 1180,
        height: 820,
        dark: true,
        device: 'tablet',
        foldable: false,
      });
    } finally {
      rmSync(notesDarkStage.staging, { recursive: true, force: true });
    }
  }

  if (groupFilter === 'all' || groupFilter === 'notes') {
    const notesLightStage = createStagedProject('notes-light');
    try {
      await captureFrame(notesLightStage.appDir, notesLightStage.staging, {
        name: 'preview-notes-phone',
        width: 390,
        height: 844,
        dark: false,
        device: 'phone',
        foldable: false,
      });
      await captureFrame(notesLightStage.appDir, notesLightStage.staging, {
        name: 'preview-notes-fold',
        width: 760,
        height: 800,
        dark: false,
        device: 'phone',
        foldable: true,
      });
      await captureFrame(notesLightStage.appDir, notesLightStage.staging, {
        name: 'preview-notes-tablet',
        width: 1180,
        height: 820,
        dark: false,
        device: 'tablet',
        foldable: false,
      });
    } finally {
      rmSync(notesLightStage.staging, { recursive: true, force: true });
    }
  }

  if (groupFilter === 'all' || groupFilter === 'empty') {
    const stage = createStagedProject('empty');
    try {
      await captureFrame(stage.appDir, stage.staging, {
        name: 'preview-empty-phone',
        width: 320,
        height: 640,
        dark: false,
        device: 'phone',
        foldable: false,
      });
    } finally {
      rmSync(stage.staging, { recursive: true, force: true });
    }
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
