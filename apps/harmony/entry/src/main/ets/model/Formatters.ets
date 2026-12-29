import { ThemeMode, TimeFilter, TransferFilter, TransferSession } from './Types';

export const DEFAULT_SERVER_URL: string = 'https://acornhop.aimo.plus';

export function normalizeServerUrl(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) {
    return DEFAULT_SERVER_URL;
  }
  let url = trimmed;
  if (!url.startsWith('http://') && !url.startsWith('https://')) {
    url = 'https://' + url;
  }
  while (url.endsWith('/')) {
    url = url.slice(0, url.length - 1);
  }
  return url;
}

// Upgrade only the previous official endpoint. Keep self-hosted URLs intact.
export function restoredServerUrl(raw: string): string {
  const saved = normalizeServerUrl(raw);
  return saved === 'https://zs.aimo.plus' ? DEFAULT_SERVER_URL : saved;
}

export function toWebSocketUrl(serverUrl: string): string {
  const normalized = normalizeServerUrl(serverUrl);
  if (normalized.startsWith('https://')) {
    return 'wss://' + normalized.slice('https://'.length);
  }
  if (normalized.startsWith('http://')) {
    return 'ws://' + normalized.slice('http://'.length);
  }
  return 'wss://' + normalized;
}

export function isImageMimeType(mimeType: string | null | undefined): boolean {
  if (!mimeType) {
    return false;
  }
  return mimeType.toLowerCase().startsWith('image/');
}

export function formatSize(bytes: number): string {
  if (bytes < 0) {
    return '0 B';
  }
  if (bytes < 1024) {
    return `${Math.round(bytes)} B`;
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`;
  }
  if (bytes < 1024 * 1024 * 1024) {
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }
  return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GB`;
}

export function formatEta(seconds: number): string {
  if (!isFinite(seconds) || seconds < 0) {
    return '0s';
  }
  if (seconds < 60) {
    return `${Math.round(seconds)}s`;
  }
  if (seconds < 3600) {
    return `${Math.round(seconds / 60)}m`;
  }
  return `${Math.round(seconds / 3600)}h`;
}

export function formatRelativeTime(timestampSeconds: number, nowMs?: number): string {
  const now = nowMs !== undefined ? nowMs : Date.now();
  const diff = Math.max(0, now / 1000 - timestampSeconds);
  if (diff < 60) {
    return '刚刚';
  }
  if (diff < 3600) {
    return `${Math.floor(diff / 60)}分钟前`;
  }
  if (diff < 86400) {
    return `${Math.floor(diff / 3600)}小时前`;
  }
  if (diff < 604800) {
    return `${Math.floor(diff / 86400)}天前`;
  }
  const d = new Date(timestampSeconds * 1000);
  return `${d.getMonth() + 1}/${d.getDate()}`;
}

export function isInTimeFilter(
  transfer: TransferSession,
  filter: TimeFilter,
  nowMs?: number
): boolean {
  if (filter === 'all') {
    return true;
  }
  const now = nowMs !== undefined ? nowMs : Date.now();
  const diff = now - transfer.createdAt * 1000;
  const day = 24 * 60 * 60 * 1000;
  if (filter === 'today') {
    return diff < day;
  }
  if (filter === 'week') {
    return diff < 7 * day;
  }
  if (filter === 'month') {
    return diff < 30 * day;
  }
  return true;
}

export function filterTransfers(
  transfers: TransferSession[],
  typeFilter: TransferFilter,
  searchQuery: string,
  timeFilter: TimeFilter = 'all',
  nowMs?: number
): TransferSession[] {
  const q = searchQuery.trim().toLowerCase();
  const result: TransferSession[] = [];
  for (let i = 0; i < transfers.length; i++) {
    const t = transfers[i];
    const firstItem = t.items && t.items.length > 0 ? t.items[0] : undefined;
    if (typeFilter !== 'all') {
      if (!firstItem || firstItem.type !== typeFilter) {
        continue;
      }
    }
    if (timeFilter !== 'all' && !isInTimeFilter(t, timeFilter, nowMs)) {
      continue;
    }
    if (q.length > 0) {
      let matched = false;
      if (t.items) {
        for (let j = 0; j < t.items.length; j++) {
          const item = t.items[j];
          const nameMatch = item.name ? item.name.toLowerCase().includes(q) : false;
          const contentMatch = item.content ? item.content.toLowerCase().includes(q) : false;
          if (nameMatch || contentMatch) {
            matched = true;
            break;
          }
        }
      }
      if (!matched && t.originalFileName && t.originalFileName.toLowerCase().includes(q)) {
        matched = true;
      }
      if (!matched) {
        continue;
      }
    }
    result.push(t);
  }
  return result;
}

// Count only records appended after the last item matching the current filter.
// First loads and refreshes without an overlapping item are not new arrivals.
export function countNewTransfers(items: TransferSession[], previousId: string): number {
  if (previousId) {
    for (let i = items.length - 1; i >= 0; i--) {
      if (items[i].id === previousId) {
        return items.length - i - 1;
      }
    }
  }
  return 0;
}

export function buildNoteEmbedUrl(
  serverUrl: string,
  noteId: string,
  accessToken: string,
  userId: string,
  displayName: string,
  query?: string,
  matchStart?: number,
  matchEnd?: number,
  theme?: ThemeMode
): string {
  const base = normalizeServerUrl(serverUrl);
  let url =
    `${base}/#/notes/embed/${encodeURIComponent(noteId)}` +
    `?access_token=${encodeURIComponent(accessToken)}` +
    `&user_id=${encodeURIComponent(userId)}` +
    `&user_name=${encodeURIComponent(displayName)}`;
  if (theme) {
    url += `&theme=${theme}`;
  }
  const trimmedQ = query ? query.trim() : '';
  if (trimmedQ.length > 0) {
    url += `&q=${encodeURIComponent(trimmedQ)}`;
    if (matchStart !== undefined && matchEnd !== undefined && matchStart >= 0 && matchEnd >= matchStart) {
      url += `&start=${matchStart}&end=${matchEnd}`;
    }
  }
  return url;
}

export function guessMimeTypeFromName(fileName: string): string {
  const lower = fileName.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.gif')) {
    return 'image/gif';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) {
    return 'image/heic';
  }
  if (lower.endsWith('.svg')) {
    return 'image/svg+xml';
  }
  if (lower.endsWith('.pdf')) {
    return 'application/pdf';
  }
  if (lower.endsWith('.txt') || lower.endsWith('.log')) {
    return 'text/plain';
  }
  if (lower.endsWith('.md')) {
    return 'text/markdown';
  }
  if (lower.endsWith('.json')) {
    return 'application/json';
  }
  if (lower.endsWith('.zip')) {
    return 'application/zip';
  }
  if (lower.endsWith('.mp4')) {
    return 'video/mp4';
  }
  if (lower.endsWith('.mov')) {
    return 'video/quicktime';
  }
  if (lower.endsWith('.mp3')) {
    return 'audio/mpeg';
  }
  if (lower.endsWith('.m4a')) {
    return 'audio/mp4';
  }
  if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.xls') || lower.endsWith('.xlsx')) {
    return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  }
  if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) {
    return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
  }
  return 'application/octet-stream';
}

export function sanitizeFileName(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) {
    return 'download';
  }
  const slashIdx = Math.max(trimmed.lastIndexOf('/'), trimmed.lastIndexOf('\\'));
  const base = slashIdx >= 0 ? trimmed.slice(slashIdx + 1) : trimmed;
  const cleaned = base.replace(/[<>:"|?*]/g, '_');
  return cleaned.length > 0 ? cleaned : 'download';
}

export function utf8ByteLength(str: string): number {
  let bytes = 0;
  for (let i = 0; i < str.length; i++) {
    const code = str.charCodeAt(i);
    if (code < 0x80) {
      bytes += 1;
    } else if (code < 0x800) {
      bytes += 2;
    } else if (code >= 0xd800 && code <= 0xdbff && i + 1 < str.length) {
      bytes += 4;
      i++;
    } else {
      bytes += 3;
    }
  }
  return bytes;
}

export function isLongTextPreview(content: string | undefined): boolean {
  if (!content) {
    return false;
  }
  const lines = content.split('\n');
  if (lines.length > 2) {
    return true;
  }
  return content.length > 84;
}
