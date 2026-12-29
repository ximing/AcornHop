import { Service } from '@rabjs/react';
import { AuthService } from '../../services/auth.service';
import { ApiService } from '../../services/api.service';
import { SocketService } from '../../services/socket.service';
import { mergeRefreshedTransfers, upsertTransferSession } from './transfer-state';
import { MAX_INLINE_BYTES, type DroppedTransferFile } from './drop-files';
import type { TransferSession } from '@zen-send/shared';

import { filterTransfers, type TimeFilter, type TransferFilter } from './transfer-view';
import { downloadTransferFile } from '../../lib/save-download';
import { ToastService } from '../../components/toast/toast.service';

export interface Activity {
  id: string;
  name: string;
  size: number;
  type?: string;
  direction: 'upload' | 'download';
  time: number;
}

export interface UploadingFile {
  id: string;
  name: string;
  size: number;
  type?: string;
  progress: number;
  status: 'pending' | 'uploading' | 'completed' | 'failed' | 'cancelled';
  sessionId?: string;
  error?: string;
  speed?: number;
  eta?: number;
  startTime?: number;
  uploadedBytes?: number;
}

export class HomeService extends Service {
  transfers: TransferSession[] = [];
  filter: TransferFilter = 'all';
  timeFilter: TimeFilter = 'all';
  searchQuery = '';
  draft = '';
  activity: Activity[] = [];
  isLoading = false;
  isLoadingOlder = false;
  error: string | null = null;
  uploadingFiles: UploadingFile[] = [];
  previewTransfer: TransferSession | null = null;
  deleteConfirmId: string | null = null;
  hasMore = true;
  localSendVersion = 0;
  incomingVersion = 0;
  private transfersRequestSeq = 0;
  private _fileData = new Map<string, DroppedTransferFile>();
  private _activeUploads = new Map<string, AbortController>();

  get authService() {
    return this.resolve(AuthService);
  }

  get apiService() {
    return this.resolve(ApiService);
  }

  get socketService() {
    return this.resolve(SocketService);
  }

  get filteredTransfers() {
    return filterTransfers(this.transfers, this.filter, this.timeFilter, this.searchQuery);
  }

  get hasFilters() {
    return this.filter !== 'all' || this.timeFilter !== 'all' || this.searchQuery.trim() !== '';
  }

  resetFilters() {
    this.filter = 'all';
    this.timeFilter = 'all';
    this.searchQuery = '';
  }

  resetWorkspace() {
    this.transfersRequestSeq++;
    this.transfers = [];
    this.draft = '';
    this.activity = [];
    this.uploadingFiles = [];
    for (const controller of this._activeUploads.values()) controller.abort();
    this._activeUploads.clear();
    this._fileData.clear();
    this.previewTransfer = null;
    this.hasMore = true;
    this.isLoading = false;
    this.isLoadingOlder = false;
    this.error = null;
    this.resetFilters();
  }

  private get toast() {
    return this.resolve(ToastService);
  }

  private recordActivity(item: Activity) {
    this.activity = [item, ...this.activity.filter((a) => a.id !== item.id)].slice(0, 100);
  }

  async download(transfer: TransferSession) {
    const owner = this.authService.user?.id;
    if (!owner || (transfer.userId && owner !== transfer.userId)) return 'failed';
    const first = transfer.items?.[0];
    const name = transfer.originalFileName || first?.name || '文件';
    const result = await downloadTransferFile(
      {
        id: transfer.id,
        originalFileName: name,
        inlineText: first?.storageType === 'db' ? first.content : undefined,
      },
      (id) => this.apiService.getTransferDownloadUrl(id),
      (message, type) => this.toast.show(message, type)
    );
    if (result === 'requested' && owner === this.authService.user?.id) {
      // Browsers don't expose whether an attachment was saved or cancelled.
      this.recordActivity({
        id: 'download-' + transfer.id,
        direction: 'download',
        name,
        size: transfer.totalSize,
        type: first?.mimeType || transfer.contentType,
        time: Date.now(),
      });
    }
    return result;
  }

  async deleteRecords(records: TransferSession[]) {
    const owner = this.authService.user?.id;
    const confirmed = await this.toast.confirm(
      records.length === 1
        ? '确定删除这条传输记录？所有设备都会同步删除。'
        : `确定删除这 ${records.length} 条传输记录？所有设备都会同步删除。`
    );
    if (!confirmed) return;
    const removed = new Set<string>();
    // Limit simultaneous requests when a long range is selected.
    for (let i = 0; i < records.length; i += 4) {
      if (owner !== this.authService.user?.id) return;
      const group = records.slice(i, i + 4);
      const results = await Promise.allSettled(
        group.map((row) => this.apiService.deleteTransfer(row.id))
      );
      results.forEach((result, index) => {
        if (result.status === 'fulfilled') removed.add(group[index].id);
      });
    }
    if (owner !== this.authService.user?.id) return;
    if (removed.size) {
      this.transfers = this.transfers.filter((t) => !removed.has(t.id));
      if (this.transfers.length === 0 && this.hasMore) void this.loadTransfers();
      else void this.refreshTransfers();
    }
    const failed = records.length - removed.size;
    this.toast.show(
      failed ? `${failed} 条记录删除失败，请重试` : `已删除 ${removed.size} 条记录`,
      failed ? 'error' : 'success'
    );
    return removed;
  }

  setSearchQuery(query: string) {
    this.searchQuery = query;
  }

  setTypeFilter(filter: TransferFilter) {
    this.filter = filter;
  }

  setTimeFilter(filter: TimeFilter) {
    this.timeFilter = filter;
  }

  setPreviewTransfer(transfer: TransferSession | null) {
    this.previewTransfer = transfer;
  }

  setDeleteConfirm(id: string | null) {
    this.deleteConfirmId = id;
  }

  markTransferComplete(sessionId: string) {
    const transfer = this.transfers.find((t) => t.id === sessionId);
    if (transfer) {
      transfer.status = 'completed';
      this.transfers = [...this.transfers];
    }
  }

  addTransfer(session: TransferSession): boolean {
    const { transfers, isNew } = upsertTransferSession(this.transfers, session);
    this.transfers = transfers;
    if (isNew) this.incomingVersion += 1;
    return isNew;
  }

  private getActiveUploadIds(): Set<string> {
    const ids = new Set<string>();
    for (const file of this.uploadingFiles) {
      if (file.status === 'pending' || file.status === 'uploading' || file.status === 'failed') {
        ids.add(file.id);
        if (file.sessionId) ids.add(file.sessionId);
      }
    }
    return ids;
  }

  private async fetchLatestTransfers(limit: number): Promise<{
    transfers: TransferSession[];
    hasMore: boolean;
  }> {
    return this.apiService.get<{
      transfers: TransferSession[];
      hasMore: boolean;
    }>(`/api/transfers?limit=${limit}`);
  }

  private applyFetchedTransfers(fetched: TransferSession[], hasMore: boolean) {
    this.error = null;
    const hadTransfers = this.transfers.length > 0;
    this.transfers = mergeRefreshedTransfers(
      this.transfers,
      fetched,
      this.getActiveUploadIds(),
      hasMore
    );
    if (!hadTransfers || this.transfers.length <= fetched.length) {
      this.hasMore = hasMore;
    }
  }

  async loadTransfers(limit = 50) {
    const seq = ++this.transfersRequestSeq;
    this.isLoading = true;
    this.error = null;
    try {
      const result = await this.fetchLatestTransfers(limit);
      if (seq !== this.transfersRequestSeq) return;
      this.applyFetchedTransfers(result.transfers || [], result.hasMore);
    } catch (e) {
      if (seq !== this.transfersRequestSeq) return;
      this.error = e instanceof Error ? e.message : 'Failed to load transfers';
    } finally {
      if (seq === this.transfersRequestSeq) this.isLoading = false;
    }
  }

  async refreshTransfers(limit = 50) {
    const seq = ++this.transfersRequestSeq;
    try {
      const result = await this.fetchLatestTransfers(limit);
      if (seq !== this.transfersRequestSeq) return;
      this.applyFetchedTransfers(result.transfers || [], result.hasMore);
    } catch {
      // Silent background refresh should not disrupt the current view.
    } finally {
      if (seq === this.transfersRequestSeq) this.isLoading = false;
    }
  }

  async loadOlderTransfers(limit = 50) {
    if (this.isLoadingOlder || !this.hasMore || this.transfers.length === 0) return;
    this.isLoadingOlder = true;
    this.error = null;
    const owner = this.authService.user?.id;
    try {
      const first = this.transfers[0];
      const result = await this.apiService.get<{
        transfers: TransferSession[];
        hasMore: boolean;
      }>(`/api/transfers?limit=${limit}&beforeCreatedAt=${first.createdAt}&beforeId=${first.id}`);
      if (owner !== this.authService.user?.id) return;
      const older = result.transfers || [];
      const existingIds = new Set(this.transfers.map((t) => t.id));
      const newTransfers = older.filter((t) => !existingIds.has(t.id));
      this.transfers = [...newTransfers, ...this.transfers];
      this.hasMore = result.hasMore;
    } catch (e) {
      if (owner === this.authService.user?.id)
        this.error = e instanceof Error ? e.message : 'Failed to load older transfers';
    } finally {
      if (owner === this.authService.user?.id) this.isLoadingOlder = false;
    }
  }

  async sendFiles(files: DroppedTransferFile[]) {
    if (files.length === 0) return;

    this.resetFilters();
    this.localSendVersion += 1;

    const pending: UploadingFile[] = [];
    const placeholders: TransferSession[] = [];
    for (const file of files) {
      const uploadId = `upload-${Date.now()}-${Math.random().toString(36).slice(2)}`;
      const uploadingFile: UploadingFile = {
        id: uploadId,
        name: file.name,
        size: file.size,
        type: file.type,
        progress: 0,
        status: 'pending',
      };
      pending.push(uploadingFile);
      this._fileData.set(uploadId, file);

      const tempSession: TransferSession = {
        id: uploadId,
        userId: this.authService.user?.id || '',
        sourceDeviceId: this.socketService.getDeviceId(),
        targetDeviceId: null,
        status: 'pending',
        s3Bucket: '',
        s3Key: '',
        originalFileName: file.name,
        totalSize: file.size,
        chunkCount: 0,
        receivedChunks: 0,
        contentType: file.type || 'application/octet-stream',
        ttlExpiresAt: 0,
        createdAt: Math.floor(Date.now() / 1000),
        items: [
          {
            id: `temp-item-${uploadId}`,
            sessionId: uploadId,
            type: 'file',
            name: file.name,
            mimeType: file.type || 'application/octet-stream',
            size: file.size,
            content: undefined,
            thumbnailKey: undefined,
            storageType: 's3',
            createdAt: Math.floor(Date.now() / 1000),
          },
        ],
      };
      placeholders.push(tempSession);
    }
    this.uploadingFiles = [...this.uploadingFiles, ...pending];
    this.transfers = [...this.transfers, ...placeholders];
    this.startPendingUploads();
  }

  private startPendingUploads() {
    // A directory may contain hundreds of files. Keep the task list responsive.
    for (const file of this.uploadingFiles) {
      if (this._activeUploads.size >= 3) break;
      if (file.status !== 'pending' || this._activeUploads.has(file.id)) continue;
      const data = this._fileData.get(file.id);
      if (!data) continue;
      const controller = new AbortController();
      this._activeUploads.set(file.id, controller);
      void this.executeUpload(file.id, data, controller.signal).finally(() => {
        controller.abort();
        this._activeUploads.delete(file.id);
        this.startPendingUploads();
      });
    }
  }

  private async executeUpload(uploadId: string, file: DroppedTransferFile, signal: AbortSignal) {
    const owner = this.authService.user?.id;
    const cancelledDuringInit = async (sessionId: string) => {
      if (!signal.aborted) return false;
      if (owner === this.authService.user?.id) {
        await this.apiService.deleteTransfer(sessionId).catch(() => {});
        this.removeTransferForUpload(uploadId, sessionId);
      }
      return true;
    };
    const CHUNK_SIZE = 5 * 1024 * 1024;
    const startTime = Date.now();
    const speedSamples: number[] = [];
    let lastUpdateTime = startTime;
    let lastUploadedBytes = 0;

    this.updateUploadStatus(uploadId, { startTime, uploadedBytes: 0 });

    const updateSpeedAndEta = (uploadedBytes: number) => {
      const now = Date.now();
      const elapsed = (now - lastUpdateTime) / 1000;
      const bytesDelta = uploadedBytes - lastUploadedBytes;

      if (elapsed >= 0.5 && bytesDelta > 0) {
        const currentSpeed = bytesDelta / elapsed;
        speedSamples.push(currentSpeed);
        if (speedSamples.length > 5) speedSamples.shift();

        const avgSpeed = speedSamples.reduce((a, b) => a + b, 0) / speedSamples.length;
        const remainingBytes = file.size - uploadedBytes;
        const eta = avgSpeed > 0 ? remainingBytes / avgSpeed : 0;

        this.updateUploadStatus(uploadId, { speed: avgSpeed, eta, uploadedBytes });
        lastUpdateTime = now;
        lastUploadedBytes = uploadedBytes;
      }
    };

    try {
      this.updateUploadStatus(uploadId, { status: 'uploading' });

      const sourceDeviceId = this.socketService.getDeviceId();

      const isTextFile =
        file.type?.startsWith('text/') ||
        file.name.endsWith('.txt') ||
        file.name.endsWith('.md') ||
        file.name.endsWith('.json');

      if (isTextFile && file.size <= MAX_INLINE_BYTES) {
        const content =
          file.data instanceof Blob ? await file.data.text() : new TextDecoder().decode(file.data);
        if (signal.aborted) return;
        const { sessionId } = await this.apiService.post<{ sessionId: string }>(
          '/api/transfers/init',
          {
            sourceDeviceId,
            type: 'text',
            fileName: file.name,
            contentType: file.type || 'text/plain',
            totalSize: file.size,
            content,
          }
        );

        if (await cancelledDuringInit(sessionId)) return;
        this.updateUploadStatus(uploadId, {
          status: 'completed',
          progress: 100,
          sessionId,
          speed: 0,
          eta: 0,
          uploadedBytes: file.size,
        });
        if (!this.socketService.isConnected) {
          void this.refreshTransfers();
        }
      } else {
        const chunkCount = Math.max(1, Math.ceil(file.size / CHUNK_SIZE));
        const { sessionId, presignedUrls } = await this.apiService.post<{
          sessionId: string;
          presignedUrls: string[];
        }>('/api/transfers/init', {
          sourceDeviceId,
          type: 'file',
          fileName: file.name,
          contentType: file.type || 'application/octet-stream',
          totalSize: file.size,
          chunkCount,
        });

        if (await cancelledDuringInit(sessionId)) return;
        this.updateUploadStatus(uploadId, { sessionId });
        let nextIndex = 0;
        let uploadedBytes = 0;
        const uploadNext = async () => {
          while (!signal.aborted && nextIndex < presignedUrls.length) {
            const index = nextIndex++;
            const start = index * CHUNK_SIZE;
            const chunk = file.data.slice(start, start + CHUNK_SIZE);
            const etag = await this.uploadChunkToS3(presignedUrls[index], chunk, signal);
            if (signal.aborted) return;
            await this.apiService.post(`/api/transfers/${sessionId}/chunks`, {
              chunkIndex: index,
              etag,
            });
            if (signal.aborted) return;
            uploadedBytes += chunk instanceof Blob ? chunk.size : chunk.byteLength;
            const progress = file.size ? Math.round((uploadedBytes * 100) / file.size) : 100;
            this.updateUploadStatus(uploadId, { progress, uploadedBytes });
            updateSpeedAndEta(uploadedBytes);
          }
        };
        await Promise.all(Array.from({ length: Math.min(3, presignedUrls.length) }, uploadNext));
        if (signal.aborted) return;
        await this.apiService.post(`/api/transfers/${sessionId}/complete`);
        if (signal.aborted) return;

        this.updateUploadStatus(uploadId, {
          status: 'completed',
          progress: 100,
          sessionId,
          speed: 0,
          eta: 0,
          uploadedBytes: file.size,
        });
        if (!this.socketService.isConnected) {
          void this.refreshTransfers();
        }
      }
    } catch (error) {
      if (signal.aborted) return;
      this.updateUploadStatus(uploadId, {
        status: 'failed',
        error: error instanceof Error ? error.message : 'Upload failed',
      });
    }
  }

  private async uploadChunkToS3(
    url: string,
    chunk: Blob | ArrayBuffer,
    signal: AbortSignal
  ): Promise<string> {
    const response = await fetch(url, {
      method: 'PUT',
      body: chunk,
      signal,
      headers: { 'Content-Type': 'application/octet-stream' },
    });
    if (!response.ok) throw new Error(`Chunk upload failed: ${response.status}`);
    return response.headers.get('ETag') || '';
  }

  private updateUploadStatus(uploadId: string, updates: Partial<UploadingFile>) {
    const prev = this.uploadingFiles.find((f) => f.id === uploadId);
    const effectiveSessionId = updates.sessionId ?? prev?.sessionId;
    this.uploadingFiles = this.uploadingFiles.map((f) =>
      f.id === uploadId ? { ...f, ...updates } : f
    );

    if (updates.sessionId) {
      const hasServerSession = this.transfers.some(
        (t) => t.id === updates.sessionId && t.id !== uploadId && t.id !== prev?.sessionId
      );
      if (hasServerSession) {
        // Socket `transfer:new` arrived before the HTTP response; drop the temporary placeholder.
        this.transfers = this.transfers.filter(
          (t) => t.id !== uploadId && t.id !== prev?.sessionId
        );
      } else {
        this.transfers = this.transfers.map((t) =>
          t.id === uploadId || t.id === prev?.sessionId ? { ...t, id: updates.sessionId! } : t
        );
      }
    }

    if (updates.status === 'completed' && effectiveSessionId && prev) {
      this.recordActivity({
        id: 'upload-' + effectiveSessionId,
        direction: 'upload',
        name: prev.name,
        size: prev.size,
        type: prev.type,
        time: Date.now(),
      });
      this.transfers = this.transfers.map((t) =>
        t.id === effectiveSessionId ? { ...t, status: 'completed' } : t
      );
      setTimeout(() => this.removeUpload(uploadId), 2000);
    }
  }

  private removeTransferForUpload(uploadId: string, sessionId?: string) {
    this.transfers = this.transfers.filter((t) => t.id !== uploadId && t.id !== sessionId);
  }

  async cancelUpload(uploadId: string) {
    const file = this.uploadingFiles.find((f) => f.id === uploadId);
    if (!file || (file.status !== 'pending' && file.status !== 'uploading')) return;
    this._activeUploads.get(uploadId)?.abort();
    this.removeTransferForUpload(uploadId, file.sessionId);
    this.removeUpload(uploadId);
    if (file?.sessionId) {
      try {
        await this.apiService.deleteTransfer(file.sessionId);
      } catch {
        // still drop the list item
      }
    }
  }

  async discardFailedUpload(uploadId: string) {
    const file = this.uploadingFiles.find((f) => f.id === uploadId);
    if (file?.sessionId) {
      try {
        await this.apiService.deleteTransfer(file.sessionId);
      } catch {
        // ignore cleanup errors
      }
    }
    this.removeTransferForUpload(uploadId, file?.sessionId);
    this.removeUpload(uploadId);
  }

  removeUpload(uploadId: string) {
    this.uploadingFiles = this.uploadingFiles.filter((f) => f.id !== uploadId);
    this._fileData.delete(uploadId);
  }

  async retryUpload(uploadId: string) {
    const fileData = this._fileData.get(uploadId);
    if (!fileData) return;

    const existing = this.uploadingFiles.find((f) => f.id === uploadId);
    if (existing?.sessionId) {
      try {
        await this.apiService.deleteTransfer(existing.sessionId);
      } catch {
        // ignore cleanup of the previous failed session
      }
    }

    this.transfers = this.transfers.map((t) =>
      t.id === uploadId || t.id === existing?.sessionId
        ? { ...t, id: uploadId, status: 'pending' }
        : t
    );

    this.updateUploadStatus(uploadId, {
      status: 'pending',
      progress: 0,
      error: undefined,
      speed: 0,
      eta: 0,
      uploadedBytes: 0,
      sessionId: undefined,
    });

    this.startPendingUploads();
  }

  async sendText(content: string) {
    const owner = this.authService.user?.id;
    const sourceDeviceId = this.socketService.getDeviceId();
    const totalSize = new TextEncoder().encode(content).length;
    if (totalSize > MAX_INLINE_BYTES) {
      return this.sendFiles([
        {
          name: '长文本.txt',
          type: 'text/plain',
          size: totalSize,
          data: new Blob([content], { type: 'text/plain' }),
        },
      ]);
    }
    try {
      const result = await this.apiService.post<{ sessionId?: string }>('/api/transfers/init', {
        sourceDeviceId,
        type: 'text',
        fileName: 'text.txt',
        contentType: 'text/plain',
        totalSize,
        content,
      });
      if (owner !== this.authService.user?.id) return;
      this.resetFilters();
      this.localSendVersion += 1;

      // Insert optimistically if the socket event hasn't delivered the session yet;
      // when `transfer:new` arrives, `addTransfer` replaces it by `sessionId` with zero duplicates.
      const sessionId = result?.sessionId;
      if (sessionId && !this.transfers.some((t) => t.id === sessionId)) {
        const now = Math.floor(Date.now() / 1000);
        this.addTransfer({
          id: sessionId,
          userId: this.authService.user?.id || '',
          sourceDeviceId,
          targetDeviceId: null,
          status: 'completed',
          s3Bucket: '',
          s3Key: '',
          originalFileName: 'text.txt',
          totalSize,
          chunkCount: 0,
          receivedChunks: 0,
          contentType: 'text/plain',
          ttlExpiresAt: 0,
          createdAt: now,
          items: [
            {
              id: `optimistic-text-${sessionId}`,
              sessionId,
              type: 'text',
              name: 'text.txt',
              mimeType: 'text/plain',
              size: totalSize,
              content,
              thumbnailKey: undefined,
              storageType: 'db',
              createdAt: now,
            },
          ],
        });
      } else if (!sessionId) {
        void this.refreshTransfers();
      }
    } catch (e) {
      throw new Error(e instanceof Error ? e.message : 'Failed to send text');
    }
  }
}
