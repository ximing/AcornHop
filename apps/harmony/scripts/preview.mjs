// Capture real ArkUI Previewer screenshots of Zen Send across phone, foldable, and tablet sizes.
// Uses an isolated temporary staging copy with synthetic demo data so production source stays clean.
// Usage:
//   node apps/harmony/scripts/preview.mjs          # capture all (login, transfers, notes)
//   node apps/harmony/scripts/preview.mjs notes    # capture notes previews only
//   node apps/harmony/scripts/preview.mjs transfers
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

  if (mode === 'login') {
    storeSrc = storeSrc.replace(
      'async init(context: common.Context): Promise<void> {',
      `async init(context: common.Context): Promise<void> {
    this.context = context;
    this.serverUrl = 'https://zs.aimo.plus';
    this.themePreference = 'light';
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
        title: 'Zen Send 跨端协议核对',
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

    const seedCode = `async init(context: common.Context): Promise<void> {
    this.context = context;
    this.serverUrl = 'https://zs.aimo.plus';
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
      {
        id: 'tr-1',
        userId: 'u1',
        sourceDeviceId: 'MacBook Pro',
        targetDeviceId: null,
        status: 'completed',
        s3Bucket: 'zen-send',
        s3Key: 'transfers/tr-1',
        originalFileName: 'Q4-产品架构评审.pdf',
        totalSize: 4325376,
        chunkCount: 1,
        receivedChunks: 1,
        contentType: 'application/pdf',
        ttlExpiresAt: ${nowSec + 86400 * 30},
        createdAt: ${nowSec - 7200},
        items: [{
          id: 'it-1',
          sessionId: 'tr-1',
          type: 'file',
          name: 'Q4-产品架构评审.pdf',
          mimeType: 'application/pdf',
          size: 4325376,
          storageType: 's3',
          createdAt: ${nowSec - 7200}
        }]
      },
      {
        id: 'tr-2',
        userId: 'u1',
        sourceDeviceId: 'MacBook Pro',
        targetDeviceId: null,
        status: 'completed',
        s3Bucket: '',
        s3Key: '',
        originalFileName: 'untitled',
        totalSize: 168,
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
          size: 168,
          content: 'https://zs.aimo.plus\\n周五下午三点同步鸿蒙端折叠屏与平板大屏适配方案，确认分栏与折痕避让细节。',
          storageType: 'db',
          createdAt: ${nowSec - 1800}
        }]
      },
      {
        id: 'tr-3',
        userId: 'u1',
        sourceDeviceId: 'MatePad Pro',
        targetDeviceId: null,
        status: 'completed',
        s3Bucket: 'zen-send',
        s3Key: 'transfers/tr-3',
        originalFileName: '设计规范-SageAccent.fig',
        totalSize: 12845056,
        chunkCount: 3,
        receivedChunks: 3,
        contentType: 'application/octet-stream',
        ttlExpiresAt: ${nowSec + 86400 * 30},
        createdAt: ${nowSec - 420},
        items: [{
          id: 'it-3',
          sessionId: 'tr-3',
          type: 'file',
          name: '设计规范-SageAccent.fig',
          mimeType: 'application/octet-stream',
          size: 12845056,
          storageType: 's3',
          createdAt: ${nowSec - 420}
        }]
      },
      {
        id: 'tr-4',
        userId: 'u1',
        sourceDeviceId: 'Mate 80 Pro Max',
        targetDeviceId: null,
        status: 'completed',
        s3Bucket: '',
        s3Key: '',
        originalFileName: 'untitled',
        totalSize: 92,
        chunkCount: 0,
        receivedChunks: 0,
        contentType: 'text/plain',
        ttlExpiresAt: ${nowSec + 86400 * 30},
        createdAt: ${nowSec - 45},
        items: [{
          id: 'it-4',
          sessionId: 'tr-4',
          type: 'text',
          name: null,
          mimeType: 'text/plain',
          size: 92,
          content: 'Zen Send 鸿蒙原生版已支持直板手机、折叠屏双栏与平板三栏大屏布局。',
          storageType: 'db',
          createdAt: ${nowSec - 45}
        }]
      }
    ];
    this.hasMoreTransfers = false;
    this.notes = [
      { id: 'n1', title: '鸿蒙多端适配清单', sortOrder: 1, updatedAt: ${nowSec - 180} },
      { id: 'n2', title: '周末出行装备备忘', sortOrder: 2, updatedAt: ${nowSec - 7200} },
      { id: 'n3', title: 'Zen Send 跨端协议核对', sortOrder: 3, updatedAt: ${nowSec - 172800} },
      { id: 'n4', title: '会议纪要 · 12 月版本规划', sortOrder: 4, updatedAt: ${nowSec - 432000} },
      { id: 'n5', title: '常用终端命令与排障速记', sortOrder: 5, updatedAt: ${nowSec - 950000} }
    ];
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
      if (this.store.transfers.length > 1) {
        this.selectedTransfer = this.store.transfers[1];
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
    const loginStage = createStagedProject('login');
    try {
      await captureFrame(loginStage.appDir, loginStage.staging, {
        name: 'preview-login-phone',
        width: 390,
        height: 844,
        dark: false,
        device: 'phone',
        foldable: false,
      });
    } finally {
      rmSync(loginStage.staging, { recursive: true, force: true });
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

  if (groupFilter === 'all' || groupFilter === 'notes-extra') {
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

  if (groupFilter === 'notes') {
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
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
