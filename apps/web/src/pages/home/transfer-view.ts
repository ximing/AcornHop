import type { TransferSession } from '@zen-send/shared';
import { fileKind, hasTextFileName } from '../../lib/file-kind';
import { getDayGroupLabel } from '../../lib/format-time-of-day';

export type TransferFilter = 'all' | 'file' | 'image' | 'text';
export type TimeFilter = 'all' | 'today' | 'week' | 'month';
export type SortKey = 'name' | 'size' | 'date';
export interface TransferSort {
  key: SortKey;
  descending: boolean;
}

export function isMessage(t: TransferSession) {
  return t.items?.[0]?.type === 'text' && !hasTextFileName(t.originalFileName || t.items[0].name);
}

export function transferLabel(t: TransferSession) {
  return isMessage(t)
    ? t.items?.[0]?.content || '文字'
    : t.originalFileName || t.items?.[0]?.name || '文件';
}

export function transferSize(t: TransferSession) {
  return t.items?.[0]?.size || t.totalSize || 0;
}

export function transferTime(timestamp: number) {
  const date = new Date(timestamp > 1e12 ? timestamp : timestamp * 1000);
  return getDayGroupLabel(timestamp) + ' ' + date.toTimeString().slice(0, 5);
}

export function filterTransfers(
  transfers: TransferSession[],
  filter: TransferFilter,
  period: TimeFilter,
  search: string,
  now = new Date()
) {
  const start = new Date(now);
  start.setHours(0, 0, 0, 0);
  start.setDate(start.getDate() - (period === 'week' ? 6 : period === 'month' ? 29 : 0));
  const query = search.trim().toLowerCase();
  return transfers.filter((t) => {
    if (
      period !== 'all' &&
      (t.createdAt > 1e12 ? t.createdAt : t.createdAt * 1000) < start.getTime()
    )
      return false;
    const item = t.items?.[0];
    if (filter === 'text' && item?.type !== 'text') return false;
    if (filter === 'file' && isMessage(t)) return false;
    if (
      filter === 'image' &&
      (item?.type === 'text' ||
        fileKind(transferLabel(t), item?.mimeType, t.contentType) !== 'image')
    )
      return false;
    if (!query || transferLabel(t).toLowerCase().includes(query)) return true;
    return (
      t.items?.some((i) => i.type === 'text' && i.content?.toLowerCase().includes(query)) ?? false
    );
  });
}

const byName = new Intl.Collator('zh-CN', { numeric: true, sensitivity: 'base' });

export function sortTransfers(items: TransferSession[], sort: TransferSort) {
  // The service keeps records in ascending server order for the pagination cursor.
  if (sort.key === 'date') return sort.descending ? items.slice().reverse() : items;
  return items.slice().sort((a, b) => {
    const delta =
      sort.key === 'name'
        ? byName.compare(transferLabel(a), transferLabel(b))
        : transferSize(a) - transferSize(b);
    return (sort.descending ? -delta : delta) || b.createdAt - a.createdAt;
  });
}

export function toggleTransfer(
  rows: TransferSession[],
  selected: Set<string>,
  id: string,
  anchor: string | null
) {
  const next = new Set(selected);
  const end = rows.findIndex((row) => row.id === id);
  if (end < 0) return next;
  const from = anchor ? rows.findIndex((row) => row.id === anchor) : -1;
  const start = from === -1 ? end : from;
  for (const row of rows.slice(Math.min(start, end), Math.max(start, end) + 1)) {
    if (selected.has(id)) next.delete(row.id);
    else next.add(row.id);
  }
  return next;
}
