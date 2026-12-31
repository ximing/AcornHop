import { common } from '@kit.AbilityKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import {
  AuthTokens,
  AuthUser,
  AvatarPresignResult,
  DeviceInfo,
  DownloadProgress,
  DownloadUrlResult,
  ExternalLinkResult,
  IncomingSharePayload,
  InitTransferResult,
  NoteDetail,
  NoteListItem,
  NoteSearchHit,
  PickedFile,
  ThemePreference,
  TransferFilter,
  TransferListResult,
  TransferSession,
  UploadProgress,
  UploadStatus,
  UserProfile,
} from '../model/Types';
import {
  DEFAULT_SERVER_URL,
  normalizeServerUrl,
  sanitizeFileName,
  utf8ByteLength,
} from '../model/Formatters';
import { StorageService } from './StorageService';
import { ApiClient } from './ApiClient';
import { SocketClient } from './SocketClient';
import { getHarmonyDeviceName } from './PlatformService';
import { createAttempt, OidcAttempt, OidcStatus, oidcErrorText, parseCallback, startUrl } from './Oidc';

const TRANSFERS_PAGE_LIMIT = 50;
const INLINE_TEXT_MAX_BYTES = 10 * 1024;
const MULTIPART_CHUNK_SIZE = 5 * 1024 * 1024;
const MAX_UPLOAD_RETRIES = 3;
const MAX_AVATAR_BYTES = 10 * 1024 * 1024;

interface LoginBody {
  email: string;
  password: string;
}

interface RefreshBody {
  refreshToken: string;
}

interface OidcExchangeBody {
  code: string;
  verifier: string;
}

interface InitTransferBody {
  sourceDeviceId: string;
  type: 'file' | 'text';
  fileName?: string;
  contentType?: string;
  totalSize: number;
  chunkCount?: number;
  content?: string;
}

interface ChunkUploadBody {
  chunkIndex: number;
  etag: string;
}

interface UpdateProfileBody {
  nickname?: string;
  removeAvatar?: boolean;
}

interface AvatarPresignBody {
  contentType: string;
  fileSize: number;
}

interface AvatarConfirmBody {
  key: string;
}

interface EmptyBody {}

export type StoreListener = () => void;

export class AppStore {
  private static instance: AppStore | null = null;

  private storage: StorageService = new StorageService();
  private api: ApiClient;
  private socket: SocketClient;
  private context: common.Context | null = null;
  private initialized: boolean = false;
  private listeners: Set<StoreListener> = new Set();

  // Auth & Environment
  isReady: boolean = false;
  accessToken: string | null = null;
  refreshToken: string | null = null;
  user: AuthUser | null = null;
  serverUrl: string = DEFAULT_SERVER_URL;
  private oidcAttempt: OidcAttempt | null = null;
  deviceId: string = 'harmony-device';
  themePreference: ThemePreference = 'system';

  // Realtime & Devices
  socketConnected: boolean = false;
  devices: DeviceInfo[] = [];

  // Transfers
  transfers: TransferSession[] = [];
  filter: TransferFilter = 'all';
  loadingTransfers: boolean = false;
  refreshingTransfers: boolean = false;
  loadingOlderTransfers: boolean = false;
  hasMoreTransfers: boolean = true;
  uploadProgress: UploadProgress[] = [];
  downloads: DownloadProgress[] = [];

  // Notes
  notes: NoteListItem[] = [];
  loadingNotes: boolean = false;
  noteSearchQuery: string = '';
  noteSearchHits: NoteSearchHit[] = [];
  noteSearchError: string | null = null;
  noteSearchPending: number = 0;

  // Global Toast
  toastMessage: string = '';
  toastVisible: boolean = false;

  // Incoming System Share
  pendingShare: IncomingSharePayload | null = null;

  // Internal helpers
  private downloadUrlCache: Map<string, string> = new Map();
  private uploadAbortHandlers: Map<string, () => void> = new Map();
  private cancelledUploads: Set<string> = new Set();
  private toastTimer: number = -1;
  private noteSearchTimer: number = -1;
  private noteSearchSeq: number = 0;

  private constructor() {
    this.api = new ApiClient({
      getServerUrl: () => this.serverUrl,
      getAccessToken: () => this.accessToken,
      refreshToken: () => this.doRefreshToken(),
      onUnauthorized: () => this.handleUnauthorized(),
    });
    this.socket = new SocketClient({
      onConnectionChange: (connected: boolean) => {
        this.socketConnected = connected;
        this.emitChange();
      },
      onTransferNew: (session: TransferSession) => {
        const added = this.addTransferIfMissing(session);
        if (added) {
          const title = session.sourceDeviceId || 'New Transfer';
          const first = session.items && session.items.length > 0 ? session.items[0] : undefined;
          const body = first?.name || (first?.content ? first.content.slice(0, 32) : '收到新传输');
          this.showToast(`${title}: ${body}`);
        }
      },
      onTransferProgress: (sessionId: string, progress: number, speed: number) => {
        this.updateUploadProgressByServerId(sessionId, progress, speed);
      },
      onDeviceList: (devices: DeviceInfo[]) => {
        this.devices = devices;
        this.emitChange();
      },
    });
  }

  static getInstance(): AppStore {
    if (!AppStore.instance) {
      AppStore.instance = new AppStore();
    }
    return AppStore.instance;
  }

  subscribe(listener: StoreListener): () => void {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  }

  private emitChange(): void {
    this.listeners.forEach((fn: StoreListener) => {
      try {
        fn();
      } catch {
        // ignore UI callback errors
      }
    });
  }

  get isAuthenticated(): boolean {
    return this.accessToken !== null && this.accessToken.length > 0;
  }

  get isNoteSearching(): boolean {
    return this.noteSearchPending > 0 || this.noteSearchTimer !== -1;
  }

  async init(context: common.Context): Promise<void> {
    this.context = context;
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    try {
      await this.storage.init(context);
      this.serverUrl = await this.storage.loadServerUrl();
      this.deviceId = await this.storage.loadOrCreateDeviceId();
      this.themePreference = await this.storage.loadTheme();
      this.downloads = await this.storage.loadDownloads();
      const tokens = await this.storage.loadTokens();
      if (tokens) {
        this.accessToken = tokens.accessToken;
        this.refreshToken = tokens.refreshToken;
        this.user = tokens.user;
      }
    } finally {
      this.isReady = true;
      this.emitChange();
    }
    if (this.isAuthenticated) {
      this.connectSocket();
      void this.loadTransfers();
      void this.loadProfile().catch(() => {});
    }
  }

  onForeground(): void {
    if (this.isAuthenticated && !this.socketConnected) {
      this.connectSocket();
    }
  }

  onBackground(): void {
    // Keep socket clean; foreground reconnects immediately
  }

  setPendingShare(payload: IncomingSharePayload | null): void {
    this.pendingShare = payload;
    this.emitChange();
  }

  showToast(message: string): void {
    this.toastMessage = message;
    this.toastVisible = true;
    this.emitChange();
    if (this.toastTimer !== -1) {
      clearTimeout(this.toastTimer);
    }
    this.toastTimer = setTimeout(() => {
      this.toastTimer = -1;
      this.toastVisible = false;
      this.emitChange();
    }, 2200);
  }

  // ---- Theme ----

  async setThemePreference(pref: ThemePreference): Promise<void> {
    this.themePreference = pref;
    await this.storage.saveTheme(pref);
    this.emitChange();
  }

  async toggleTheme(currentlyDark: boolean): Promise<void> {
    await this.setThemePreference(currentlyDark ? 'light' : 'dark');
  }

  // ---- Auth ----

  async saveServerUrl(url: string): Promise<void> {
    this.serverUrl = await this.storage.saveServerUrl(url);
    this.emitChange();
  }

  async login(email: string, password: string, rawServerUrl: string): Promise<void> {
    const normalized = await this.storage.saveServerUrl(rawServerUrl);
    this.serverUrl = normalized;
    const body: LoginBody = { email: email.trim(), password };
    const tokens = await this.api.post<AuthTokens>('/api/auth/login', body, false, normalized);
    await this.applyAuthenticatedTokens(tokens);
  }

  async register(email: string, password: string, rawServerUrl: string): Promise<void> {
    const normalized = await this.storage.saveServerUrl(rawServerUrl);
    this.serverUrl = normalized;
    const body: LoginBody = { email: email.trim(), password };
    const tokens = await this.api.post<AuthTokens>('/api/auth/register', body, false, normalized);
    await this.applyAuthenticatedTokens(tokens);
  }

  async loginWithQr(tokens: AuthTokens, rawServerUrl: string): Promise<void> {
    const normalized = await this.storage.saveServerUrl(rawServerUrl);
    this.serverUrl = normalized;
    await this.applyAuthenticatedTokens(tokens);
  }

  async oidcEnabled(rawServerUrl: string): Promise<boolean> {
    const normalized = normalizeServerUrl(rawServerUrl);
    if (!normalized.startsWith('https://') && !normalized.startsWith('http://')) {
      return false;
    }
    const status = await this.api.getPlain<OidcStatus>('/api/auth/oidc/status', normalized);
    return status !== null && status.enabled === true;
  }

  beginOidc(rawServerUrl: string): string {
    const attempt = createAttempt(normalizeServerUrl(rawServerUrl), Date.now());
    this.oidcAttempt = attempt;
    return startUrl(attempt);
  }

  async completeOidc(uri: string): Promise<void> {
    const attempt = this.oidcAttempt;
    const parsed = parseCallback(uri);
    if (attempt === null || parsed === null || Date.now() - attempt.started > 600000 || parsed.state !== attempt.state) {
      throw new Error(oidcErrorText('OIDC_STATE'));
    }
    if (parsed.error.length > 0) {
      this.oidcAttempt = null;
      throw new Error(oidcErrorText(parsed.error));
    }
    if (parsed.code.length === 0) {
      throw new Error(oidcErrorText('OIDC_STATE'));
    }
    const body: OidcExchangeBody = { code: parsed.code, verifier: attempt.verifier };
    const tokens = await this.api.post<AuthTokens>('/api/auth/oidc/exchange', body, false, attempt.server);
    this.oidcAttempt = null;
    this.serverUrl = await this.storage.saveServerUrl(attempt.server);
    await this.applyAuthenticatedTokens(tokens);
  }

  private async applyAuthenticatedTokens(tokens: AuthTokens): Promise<void> {
    await this.storage.saveTokens(tokens);
    this.accessToken = tokens.accessToken;
    this.refreshToken = tokens.refreshToken;
    this.user = tokens.user;
    this.downloadUrlCache.clear();
    this.emitChange();
    this.connectSocket();
    void this.loadTransfers();
    void this.loadNotes().catch(() => {});
    void this.loadProfile().catch(() => {});
  }

  async logout(): Promise<void> {
    const currentRefresh = this.refreshToken;
    const currentServer = this.serverUrl;
    try {
      if (this.accessToken && currentRefresh) {
        const body: RefreshBody = { refreshToken: currentRefresh };
        await this.api.post<Object>('/api/auth/logout', body, true, currentServer);
      }
    } catch {
      // Clear local session regardless of server logout errors
    } finally {
      this.socket.disconnect();
      await this.storage.clearTokens();
      this.accessToken = null;
      this.refreshToken = null;
      this.user = null;
      this.transfers = [];
      this.notes = [];
      this.devices = [];
      this.uploadProgress = [];
      this.downloadUrlCache.clear();
      this.socketConnected = false;
      this.emitChange();
    }
  }

  private async doRefreshToken(): Promise<boolean> {
    if (!this.refreshToken) {
      return false;
    }
    try {
      const body: RefreshBody = { refreshToken: this.refreshToken };
      const tokens = await this.api.post<AuthTokens>(
        '/api/auth/refresh',
        body,
        false,
        this.serverUrl
      );
      await this.storage.saveTokens(tokens);
      this.accessToken = tokens.accessToken;
      this.refreshToken = tokens.refreshToken;
      this.user = tokens.user;
      this.emitChange();
      this.socket.updateTokenAndReconnect(tokens.accessToken);
      return true;
    } catch {
      return false;
    }
  }

  private handleUnauthorized(): void {
    this.socket.disconnect();
    this.accessToken = null;
    this.refreshToken = null;
    this.user = null;
    this.socketConnected = false;
    void this.storage.clearTokens();
    this.emitChange();
  }

  private connectSocket(): void {
    if (!this.accessToken || !this.serverUrl) {
      return;
    }
    this.socket.connect(
      this.serverUrl,
      this.accessToken,
      this.deviceId,
      getHarmonyDeviceName(),
      'harmony'
    );
  }

  // ---- Transfers ----

  setFilter(filter: TransferFilter): void {
    this.filter = filter;
    this.emitChange();
  }

  async loadTransfers(): Promise<void> {
    if (!this.isAuthenticated) {
      return;
    }
    this.loadingTransfers = true;
    this.emitChange();
    try {
      const res = await this.api.get<TransferListResult>(
        `/api/transfers?limit=${TRANSFERS_PAGE_LIMIT}`
      );
      this.transfers = res.transfers || [];
      this.hasMoreTransfers = !!res.hasMore;
    } catch (err) {
      console.error('[ZenSend] Failed to load transfers:', err);
    } finally {
      this.loadingTransfers = false;
      this.emitChange();
    }
  }

  async refreshTransfers(): Promise<void> {
    if (!this.isAuthenticated || this.refreshingTransfers) {
      return;
    }
    this.refreshingTransfers = true;
    this.emitChange();
    try {
      const res = await this.api.get<TransferListResult>(
        `/api/transfers?limit=${TRANSFERS_PAGE_LIMIT}`
      );
      this.transfers = res.transfers || [];
      this.hasMoreTransfers = !!res.hasMore;
    } catch (err) {
      console.error('[ZenSend] Failed to refresh transfers:', err);
    } finally {
      this.refreshingTransfers = false;
      this.emitChange();
    }
  }

  async loadOlderTransfers(): Promise<void> {
    if (
      this.loadingOlderTransfers ||
      !this.hasMoreTransfers ||
      this.transfers.length === 0
    ) {
      return;
    }
    this.loadingOlderTransfers = true;
    this.emitChange();
    try {
      const first = this.transfers[0];
      const res = await this.api.get<TransferListResult>(
        `/api/transfers?limit=${TRANSFERS_PAGE_LIMIT}&beforeCreatedAt=${first.createdAt}&beforeId=${encodeURIComponent(first.id)}`
      );
      const older = res.transfers || [];
      const existingIds: Set<string> = new Set();
      for (let i = 0; i < this.transfers.length; i++) {
        existingIds.add(this.transfers[i].id);
      }
      const uniqueOlder: TransferSession[] = [];
      for (let i = 0; i < older.length; i++) {
        if (!existingIds.has(older[i].id)) {
          uniqueOlder.push(older[i]);
        }
      }
      this.transfers = uniqueOlder.concat(this.transfers);
      this.hasMoreTransfers = !!res.hasMore;
    } catch (err) {
      console.error('[ZenSend] Failed to load older transfers:', err);
    } finally {
      this.loadingOlderTransfers = false;
      this.emitChange();
    }
  }

  private addTransferIfMissing(session: TransferSession): boolean {
    for (let i = 0; i < this.transfers.length; i++) {
      if (this.transfers[i].id === session.id) {
        return false;
      }
    }
    this.transfers = this.transfers.concat([session]);
    this.emitChange();
    return true;
  }

  async deleteTransfer(sessionId: string): Promise<void> {
    await this.api.del<Object>(`/api/transfers/${encodeURIComponent(sessionId)}`);
    const next: TransferSession[] = [];
    for (let i = 0; i < this.transfers.length; i++) {
      if (this.transfers[i].id !== sessionId) {
        next.push(this.transfers[i]);
      }
    }
    this.transfers = next;
    this.downloadUrlCache.delete(sessionId);
    this.emitChange();
  }

  async sendText(rawText: string): Promise<void> {
    const text = rawText.trim();
    if (!text) {
      return;
    }
    const byteSize = utf8ByteLength(text);
    if (byteSize <= INLINE_TEXT_MAX_BYTES) {
      const body: InitTransferBody = {
        sourceDeviceId: this.deviceId,
        type: 'text',
        content: text,
        totalSize: byteSize,
        contentType: 'text/plain',
      };
      await this.api.post<InitTransferResult>('/api/transfers/init', body);
      if (!this.socketConnected) {
        await this.refreshTransfers();
      }
      return;
    }

    // Large text > 10KB: write to temp file and send through S3 file transfer pipeline
    if (!this.context) {
      throw new Error('App context unavailable');
    }
    const tempName = `text_${Date.now()}.txt`;
    const tempPath = `${this.context.cacheDir}/${tempName}`;
    const fd = fileIo.openSync(
      tempPath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY
    );
    try {
      const encoder = new util.TextEncoder();
      const bytes = encoder.encodeInto(text);
      fileIo.writeSync(fd.fd, bytes.buffer);
    } finally {
      fileIo.closeSync(fd.fd);
    }
    try {
      await this.uploadFiles([
        {
          uri: fileUri.getUriFromPath(tempPath),
          name: tempName,
          mimeType: 'text/plain',
          size: byteSize,
        },
      ]);
    } finally {
      try {
        fileIo.unlinkSync(tempPath);
      } catch {
        // ignore
      }
    }
  }

  async uploadFiles(files: PickedFile[]): Promise<void> {
    for (let i = 0; i < files.length; i++) {
      await this.uploadSingleFile(files[i]);
    }
  }

  private async uploadSingleFile(file: PickedFile): Promise<void> {
    const localSessionId = `upload-${Date.now()}-${Math.floor(Math.random() * 100000)}`;
    const entry: UploadProgress = {
      sessionId: localSessionId,
      fileName: file.name || 'Unknown',
      progress: 0,
      speed: 0,
      eta: 0,
      status: 'uploading',
    };
    this.uploadProgress = this.uploadProgress.concat([entry]);
    this.emitChange();

    let openedFile: fileIo.File | null = null;
    try {
      openedFile = fileIo.openSync(file.uri, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(openedFile.fd);
      const totalSize = stat.size;
      const mimeType = file.mimeType || 'application/octet-stream';
      const chunkCount = Math.max(1, Math.ceil(totalSize / MULTIPART_CHUNK_SIZE));

      const initBody: InitTransferBody = {
        sourceDeviceId: this.deviceId,
        type: 'file',
        fileName: file.name || 'file',
        contentType: mimeType,
        totalSize,
        chunkCount,
      };
      const initRes = await this.api.post<InitTransferResult>('/api/transfers/init', initBody);
      this.setUploadServerSessionId(localSessionId, initRes.sessionId);

      const presignedUrls = initRes.presignedUrls || [];
      if (presignedUrls.length === 0) {
        throw new Error('Server returned no presigned upload URLs');
      }
      const chunkSize = initRes.chunkSize && initRes.chunkSize > 0
        ? initRes.chunkSize
        : MULTIPART_CHUNK_SIZE;

      const totalParts = presignedUrls.length;
      let uploadedBytes = 0;
      const startTime = Date.now();

      for (let partIdx = 0; partIdx < totalParts; partIdx++) {
        if (this.cancelledUploads.has(localSessionId)) {
          throw new Error('UPLOAD_CANCELLED');
        }
        const offset = partIdx * chunkSize;
        const partLen =
          partIdx === totalParts - 1
            ? Math.max(0, totalSize - offset)
            : Math.min(chunkSize, Math.max(0, totalSize - offset));
        const chunkBuffer = new ArrayBuffer(partLen);
        if (partLen > 0) {
          fileIo.readSync(openedFile.fd, chunkBuffer, { offset, length: partLen });
        }

        let targetUrl = presignedUrls[partIdx];
        let attempts = 0;
        let partDone = false;
        let partEtag = 'etag';

        while (attempts < MAX_UPLOAD_RETRIES && !partDone) {
          if (this.cancelledUploads.has(localSessionId)) {
            throw new Error('UPLOAD_CANCELLED');
          }
          try {
            const putRes = await this.api.putBinary(
              targetUrl,
              chunkBuffer,
              totalParts === 1 ? mimeType : 'application/octet-stream',
              (abortFn: () => void) => {
                this.uploadAbortHandlers.set(localSessionId, abortFn);
              }
            );
            if (putRes.statusCode >= 200 && putRes.statusCode < 300) {
              partEtag = putRes.etag || 'etag';
              partDone = true;
            } else {
              attempts += 1;
              if (attempts >= MAX_UPLOAD_RETRIES) {
                throw new Error(`Chunk ${partIdx} failed: HTTP ${putRes.statusCode}`);
              }
            }
          } catch (err) {
            if (this.cancelledUploads.has(localSessionId)) {
              throw new Error('UPLOAD_CANCELLED');
            }
            attempts += 1;
            if (attempts >= MAX_UPLOAD_RETRIES) {
              throw err instanceof Error ? err : new Error(String(err));
            }
          }
        }

        const chunkReport: ChunkUploadBody = {
          chunkIndex: partIdx,
          etag: partEtag,
        };
        await this.api.post<Object>(
          `/api/transfers/${encodeURIComponent(initRes.sessionId)}/chunks`,
          chunkReport
        );

        uploadedBytes += partLen;
        const elapsedSec = Math.max(0.1, (Date.now() - startTime) / 1000);
        const speed = uploadedBytes / elapsedSec;
        const remaining = Math.max(0, totalSize - uploadedBytes);
        const eta = speed > 0 ? remaining / speed : 0;
        const pct = totalSize > 0 ? Math.min(99, (uploadedBytes / totalSize) * 100) : 100;
        this.updateUploadEntry(localSessionId, pct, speed, eta, 'uploading');
      }

      if (this.cancelledUploads.has(localSessionId)) {
        throw new Error('UPLOAD_CANCELLED');
      }

      const emptyBody: EmptyBody = {};
      await this.api.post<Object>(
        `/api/transfers/${encodeURIComponent(initRes.sessionId)}/complete`,
        emptyBody
      );
      this.socket.emitTransferNotify(initRes.sessionId);
      this.updateUploadEntry(localSessionId, 100, 0, 0, 'completed');
      if (!this.socketConnected) {
        await this.refreshTransfers();
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      if (msg === 'UPLOAD_CANCELLED' || this.cancelledUploads.has(localSessionId)) {
        this.updateUploadEntry(localSessionId, 0, 0, 0, 'cancelled');
      } else {
        this.updateUploadEntry(localSessionId, 0, 0, 0, 'failed');
        this.showToast(`上传失败: ${file.name}`);
      }
    } finally {
      if (openedFile) {
        try {
          fileIo.closeSync(openedFile.fd);
        } catch {
          // ignore
        }
      }
      this.uploadAbortHandlers.delete(localSessionId);
      this.cancelledUploads.delete(localSessionId);
    }
  }

  private setUploadServerSessionId(localId: string, serverId: string): void {
    const next: UploadProgress[] = [];
    for (let i = 0; i < this.uploadProgress.length; i++) {
      const p = this.uploadProgress[i];
      if (p.sessionId === localId) {
        next.push({
          sessionId: p.sessionId,
          serverSessionId: serverId,
          fileName: p.fileName,
          progress: p.progress,
          speed: p.speed,
          eta: p.eta,
          status: p.status,
        });
      } else {
        next.push(p);
      }
    }
    this.uploadProgress = next;
    this.emitChange();
  }

  private updateUploadEntry(
    localId: string,
    progress: number,
    speed: number,
    eta: number,
    status: UploadStatus
  ): void {
    const next: UploadProgress[] = [];
    for (let i = 0; i < this.uploadProgress.length; i++) {
      const p = this.uploadProgress[i];
      if (p.sessionId === localId) {
        next.push({
          sessionId: p.sessionId,
          serverSessionId: p.serverSessionId,
          fileName: p.fileName,
          progress,
          speed,
          eta,
          status,
        });
      } else {
        next.push(p);
      }
    }
    this.uploadProgress = next;
    this.emitChange();
  }

  private updateUploadProgressByServerId(serverId: string, progress: number, speed: number): void {
    for (let i = 0; i < this.uploadProgress.length; i++) {
      const p = this.uploadProgress[i];
      if (p.serverSessionId === serverId || p.sessionId === serverId) {
        this.updateUploadEntry(p.sessionId, progress, speed, 0, 'uploading');
        return;
      }
    }
  }

  async cancelUpload(localSessionId: string): Promise<void> {
    this.cancelledUploads.add(localSessionId);
    const abortFn = this.uploadAbortHandlers.get(localSessionId);
    if (abortFn) {
      abortFn();
    }
    let serverId: string | undefined = undefined;
    for (let i = 0; i < this.uploadProgress.length; i++) {
      if (this.uploadProgress[i].sessionId === localSessionId) {
        serverId = this.uploadProgress[i].serverSessionId;
        break;
      }
    }
    this.updateUploadEntry(localSessionId, 0, 0, 0, 'cancelled');
    if (serverId) {
      try {
        await this.api.del<Object>(`/api/transfers/${encodeURIComponent(serverId)}`);
      } catch {
        // ignore cleanup error
      }
    }
  }

  removeUpload(localSessionId: string): void {
    const next: UploadProgress[] = [];
    for (let i = 0; i < this.uploadProgress.length; i++) {
      if (this.uploadProgress[i].sessionId !== localSessionId) {
        next.push(this.uploadProgress[i]);
      }
    }
    this.uploadProgress = next;
    this.emitChange();
  }

  async getTransferDownloadUrl(transferId: string, forceRefresh: boolean = false): Promise<string> {
    if (!forceRefresh) {
      const cached = this.downloadUrlCache.get(transferId);
      if (cached) {
        return cached;
      }
    }
    const res = await this.api.get<DownloadUrlResult>(
      `/api/transfers/${encodeURIComponent(transferId)}/download`
    );
    if (res.downloadUrl) {
      this.downloadUrlCache.set(transferId, res.downloadUrl);
    }
    return res.downloadUrl;
  }

  getCachedDownloadUrl(transferId: string): string | null {
    return this.downloadUrlCache.get(transferId) ?? null;
  }

  async getTransferExternalLink(transferId: string): Promise<ExternalLinkResult> {
    return this.api.get<ExternalLinkResult>(
      `/api/transfers/${encodeURIComponent(transferId)}/external-link`
    );
  }

  // ---- Downloads ----

  startDownload(transfer: TransferSession): void {
    for (let i = 0; i < this.downloads.length; i++) {
      if (this.downloads[i].sessionId === transfer.id) {
        if (this.downloads[i].status === 'failed') {
          this.updateDownloadItem(transfer.id, 0, 'downloading');
          void this.executeDownload(transfer);
        }
        return;
      }
    }
    const item: DownloadProgress = {
      sessionId: transfer.id,
      transfer,
      progress: 0,
      status: 'downloading',
    };
    this.downloads = [item].concat(this.downloads);
    this.emitChange();
    void this.executeDownload(transfer);
  }

  private async executeDownload(transfer: TransferSession): Promise<void> {
    if (!this.context) {
      this.updateDownloadItem(transfer.id, 0, 'failed');
      return;
    }
    try {
      const downloadsDir = `${this.context.filesDir}/downloads`;
      try {
        fileIo.mkdirSync(downloadsDir);
      } catch {
        // Directory may already exist
      }
      const first = transfer.items && transfer.items.length > 0 ? transfer.items[0] : undefined;
      if (!first) {
        this.updateDownloadItem(transfer.id, 0, 'failed');
        return;
      }
      const safeName = sanitizeFileName(first.name || transfer.originalFileName || 'download');
      const destPath = `${downloadsDir}/${transfer.id.slice(0, 8)}_${safeName}`;

      if (first.storageType === 'db' && first.content !== undefined) {
        const fd = fileIo.openSync(
          destPath,
          fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY
        );
        try {
          const encoder = new util.TextEncoder();
          const bytes = encoder.encodeInto(first.content);
          fileIo.writeSync(fd.fd, bytes.buffer);
        } finally {
          fileIo.closeSync(fd.fd);
        }
        const uri = fileUri.getUriFromPath(destPath);
        this.updateDownloadItem(transfer.id, 100, 'completed', destPath, uri);
        await this.storage.saveDownloads(this.downloads);
        return;
      }

      const url = await this.getTransferDownloadUrl(transfer.id, true);
      if (!url) {
        this.updateDownloadItem(transfer.id, 0, 'failed');
        return;
      }
      await this.api.downloadToFile(url, destPath, (pct: number) => {
        this.updateDownloadItem(transfer.id, pct, 'downloading');
      });
      const uri = fileUri.getUriFromPath(destPath);
      this.updateDownloadItem(transfer.id, 100, 'completed', destPath, uri);
      await this.storage.saveDownloads(this.downloads);
    } catch (err) {
      console.error('[ZenSend] Download failed:', err);
      this.updateDownloadItem(transfer.id, 0, 'failed');
    }
  }

  private updateDownloadItem(
    sessionId: string,
    progress: number,
    status: 'downloading' | 'completed' | 'failed',
    localPath?: string,
    localUri?: string
  ): void {
    const next: DownloadProgress[] = [];
    for (let i = 0; i < this.downloads.length; i++) {
      const d = this.downloads[i];
      if (d.sessionId === sessionId) {
        next.push({
          sessionId: d.sessionId,
          transfer: d.transfer,
          progress,
          status,
          localPath: localPath !== undefined ? localPath : d.localPath,
          localUri: localUri !== undefined ? localUri : d.localUri,
        });
      } else {
        next.push(d);
      }
    }
    this.downloads = next;
    this.emitChange();
  }

  async ensureDownloadedLocalPath(transfer: TransferSession): Promise<string | null> {
    for (let i = 0; i < this.downloads.length; i++) {
      const d = this.downloads[i];
      if (d.sessionId === transfer.id && d.status === 'completed' && d.localPath) {
        try {
          if (fileIo.accessSync(d.localPath)) {
            return d.localPath;
          }
        } catch {
          // file missing, re-download below
        }
      }
    }
    if (!this.context) {
      return null;
    }
    const first = transfer.items && transfer.items.length > 0 ? transfer.items[0] : undefined;
    if (!first) {
      return null;
    }
    const cacheDir = `${this.context.cacheDir}/share`;
    try {
      fileIo.mkdirSync(cacheDir);
    } catch {
      // exists
    }
    const safeName = sanitizeFileName(first.name || transfer.originalFileName || 'file');
    const tempPath = `${cacheDir}/${transfer.id.slice(0, 8)}_${safeName}`;
    if (first.storageType === 'db' && first.content !== undefined) {
      const fd = fileIo.openSync(
        tempPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY
      );
      try {
        const encoder = new util.TextEncoder();
        fileIo.writeSync(fd.fd, encoder.encodeInto(first.content).buffer);
      } finally {
        fileIo.closeSync(fd.fd);
      }
      return tempPath;
    }
    const url = await this.getTransferDownloadUrl(transfer.id, true);
    if (!url) {
      return null;
    }
    await this.api.downloadToFile(url, tempPath);
    return tempPath;
  }

  removeDownload(sessionId: string): void {
    const next: DownloadProgress[] = [];
    for (let i = 0; i < this.downloads.length; i++) {
      if (this.downloads[i].sessionId !== sessionId) {
        next.push(this.downloads[i]);
      }
    }
    this.downloads = next;
    void this.storage.saveDownloads(this.downloads);
    this.emitChange();
  }

  clearCompletedDownloads(): void {
    const next: DownloadProgress[] = [];
    for (let i = 0; i < this.downloads.length; i++) {
      if (this.downloads[i].status === 'downloading') {
        next.push(this.downloads[i]);
      }
    }
    this.downloads = next;
    void this.storage.saveDownloads(this.downloads);
    this.emitChange();
  }

  // ---- Notes & Note Search ----

  async loadNotes(): Promise<void> {
    if (!this.isAuthenticated) {
      return;
    }
    this.loadingNotes = true;
    this.emitChange();
    try {
      const list = await this.api.get<NoteListItem[]>('/api/notes');
      this.notes = list || [];
    } catch (err) {
      console.error('[ZenSend] Failed to load notes:', err);
    } finally {
      this.loadingNotes = false;
      this.emitChange();
    }
  }

  async createNote(): Promise<NoteListItem> {
    const body: EmptyBody = {};
    const note = await this.api.post<NoteDetail>('/api/notes', body);
    const listItem: NoteListItem = {
      id: note.id,
      title: note.title,
      sortOrder: note.sortOrder,
      updatedAt: note.updatedAt,
    };
    this.notes = [listItem].concat(this.notes);
    this.emitChange();
    return listItem;
  }

  async deleteNote(id: string): Promise<void> {
    await this.api.del<Object>(`/api/notes/${encodeURIComponent(id)}`);
    const next: NoteListItem[] = [];
    for (let i = 0; i < this.notes.length; i++) {
      if (this.notes[i].id !== id) {
        next.push(this.notes[i]);
      }
    }
    this.notes = next;
    this.emitChange();
  }

  setNoteSearchQuery(value: string): void {
    this.noteSearchQuery = value;
    if (this.noteSearchTimer !== -1) {
      clearTimeout(this.noteSearchTimer);
      this.noteSearchTimer = -1;
    }
    const q = value.trim();
    if (!q) {
      this.noteSearchSeq += 1;
      this.noteSearchHits = [];
      this.noteSearchError = null;
      this.emitChange();
      return;
    }
    this.noteSearchTimer = setTimeout(() => {
      this.noteSearchTimer = -1;
      void this.runNoteSearch(q);
    }, 300);
    this.emitChange();
  }

  private async runNoteSearch(query: string): Promise<void> {
    const trimmed = query.trim();
    if (!trimmed) {
      return;
    }
    this.noteSearchSeq += 1;
    const seq = this.noteSearchSeq;
    this.noteSearchError = null;
    this.noteSearchPending += 1;
    this.emitChange();
    try {
      const hits = await this.api.get<NoteSearchHit[]>(
        `/api/notes/search?q=${encodeURIComponent(trimmed)}`
      );
      if (seq !== this.noteSearchSeq) {
        return;
      }
      this.noteSearchHits = hits || [];
    } catch (err) {
      if (seq !== this.noteSearchSeq) {
        return;
      }
      this.noteSearchError = err instanceof Error ? err.message : '搜索失败';
    } finally {
      this.noteSearchPending = Math.max(0, this.noteSearchPending - 1);
      this.emitChange();
    }
  }

  // ---- User Profile ----

  async loadProfile(): Promise<UserProfile> {
    const profile = await this.api.get<UserProfile>('/api/users/me');
    this.syncLocalUser(profile);
    return profile;
  }

  async updateNickname(nickname: string): Promise<UserProfile> {
    const body: UpdateProfileBody = { nickname };
    const profile = await this.api.patch<UserProfile>('/api/users/me', body);
    this.syncLocalUser(profile);
    return profile;
  }

  async removeAvatar(): Promise<UserProfile> {
    const body: UpdateProfileBody = { removeAvatar: true };
    const profile = await this.api.patch<UserProfile>('/api/users/me', body);
    this.syncLocalUser(profile);
    return profile;
  }

  async uploadAvatar(file: PickedFile): Promise<UserProfile> {
    let opened: fileIo.File | null = null;
    try {
      opened = fileIo.openSync(file.uri, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(opened.fd);
      const fileSize = stat.size;
      if (fileSize > MAX_AVATAR_BYTES) {
        throw new Error('头像文件不能超过 10MB');
      }
      const buffer = new ArrayBuffer(fileSize);
      if (fileSize > 0) {
        fileIo.readSync(opened.fd, buffer);
      }
      const contentType = file.mimeType || 'image/jpeg';
      const presignBody: AvatarPresignBody = { contentType, fileSize };
      const presign = await this.api.post<AvatarPresignResult>(
        '/api/users/me/avatar/presign',
        presignBody
      );
      const putRes = await this.api.putBinary(presign.uploadUrl, buffer, contentType);
      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        throw new Error(`Upload failed: HTTP ${putRes.statusCode}`);
      }
      const confirmBody: AvatarConfirmBody = { key: presign.key };
      const profile = await this.api.post<UserProfile>(
        '/api/users/me/avatar/confirm',
        confirmBody
      );
      this.syncLocalUser(profile);
      return profile;
    } finally {
      if (opened) {
        try {
          fileIo.closeSync(opened.fd);
        } catch {
          // ignore
        }
      }
    }
  }

  private syncLocalUser(profile: UserProfile): void {
    if (this.user) {
      this.user = {
        id: profile.id || this.user.id,
        email: profile.email || this.user.email,
        nickname: profile.nickname,
        avatarUrl: profile.avatarUrl,
      };
      if (this.accessToken && this.refreshToken) {
        const updated: AuthTokens = {
          accessToken: this.accessToken,
          refreshToken: this.refreshToken,
          user: this.user,
        };
        void this.storage.saveTokens(updated);
      }
      this.emitChange();
    }
  }
}
