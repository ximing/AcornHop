import { useCallback, useEffect, useRef, useState } from 'react';
import { observer, useService } from '@rabjs/react';
import { VList, type VListHandle } from 'virtua';
import {
  ArrowDown,
  ArrowUp,
  ArrowUpDown,
  ChevronUp,
  Copy,
  Download,
  SearchX,
  Trash2,
  X,
} from 'lucide-react';
import type { TransferSession } from '@zen-send/shared';
import { HomeService } from '../../pages/home/home.service';
import {
  isMessage,
  sortTransfers,
  toggleTransfer,
  type TransferSort,
  type SortKey,
} from '../../pages/home/transfer-view';
import { DeviceService } from '../../services/device.service';
import { ToastService } from '../toast/toast.service';
import { copyText } from '../../lib/copy-text';
import FilterTabs from '../filter-tabs';
import TransferItem from '../transfer-item';
import { PreviewModal } from '../preview-modal';

const initialSort: TransferSort = { key: 'date', descending: true };

function TransferList({ onPickFiles }: { onPickFiles: () => void }) {
  const store = useService(HomeService);
  const devices = useService(DeviceService);
  const toast = useService(ToastService);
  const list = useRef<VListHandle>(null);
  const anchor = useRef<string | null>(null);
  const atTop = useRef(true);
  const seen = useRef(store.incomingVersion);
  const [incoming, setIncoming] = useState(0);
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [sort, setSort] = useState(initialSort);
  const [busy, setBusy] = useState(false);
  const rows = sortTransfers(store.filteredTransfers, sort);
  const available = rows.filter((t) => t.status === 'completed');
  const chosen = available.filter((row) => selected.has(row.id));
  const texts = chosen.filter((row) => row.items?.[0]?.type === 'text' && row.items[0].content);
  const files = chosen.filter((row) => !isMessage(row));
  const autoLoad = sort.key === 'date' && sort.descending;
  const byDevice = new Map(devices.devices.map((device) => [device.id, device]));

  const clear = useCallback(() => {
    setSelected(new Set());
    anchor.current = null;
  }, []);

  const toTop = useCallback(() => {
    list.current?.scrollToIndex(0);
    atTop.current = true;
    setIncoming(0);
  }, []);

  useEffect(() => {
    clear();
    toTop();
  }, [store.searchQuery, store.filter, store.timeFilter, clear, toTop]);

  useEffect(() => {
    anchor.current = null;
    toTop();
  }, [sort, toTop]);

  useEffect(() => {
    const delta = store.incomingVersion - seen.current;
    seen.current = store.incomingVersion;
    if (delta > 0 && !atTop.current && !store.hasFilters && autoLoad) setIncoming((n) => n + delta);
  }, [store.incomingVersion, store.hasFilters, autoLoad]);

  useEffect(() => {
    if (store.localSendVersion > 0) {
      setSort(initialSort);
      toTop();
    }
  }, [store.localSendVersion, toTop]);

  useEffect(() => {
    if (!selected.size) return;
    const cancel = (e: KeyboardEvent) => {
      if (
        e.key === 'Escape' &&
        !e.defaultPrevented &&
        !(
          e.target instanceof Element && e.target.closest('input:not([type="checkbox"]),textarea')
        ) &&
        !document.querySelector('dialog[open],[role=dialog],[role=menu]')
      )
        clear();
    };
    window.addEventListener('keydown', cancel);
    return () => window.removeEventListener('keydown', cancel);
  }, [selected, clear]);

  const onScroll = (offset: number) => {
    const handle = list.current;
    atTop.current = offset <= 1;
    if (atTop.current) setIncoming(0);
    if (
      handle &&
      autoLoad &&
      offset > 0 &&
      offset + handle.viewportSize >= handle.scrollSize - 10 &&
      store.hasMore &&
      !store.isLoadingOlder &&
      !store.error
    )
      void store.loadOlderTransfers();
  };

  const toggle = (id: string, shift: boolean) => {
    setSelected(toggleTransfer(available, selected, id, shift ? anchor.current : null));
    if (!shift || !anchor.current) anchor.current = id;
  };

  const remove = async (records: TransferSession[]) => {
    if (busy) return;
    setBusy(true);
    try {
      const removed = await store.deleteRecords(records);
      if (removed) setSelected((prev) => new Set([...prev].filter((id) => !removed.has(id))));
    } finally {
      setBusy(false);
    }
  };

  const download = async () => {
    setBusy(true);
    try {
      let count = 0;
      for (const file of files) {
        if ((await store.download(file)) === 'requested') count++;
      }
      if (count)
        toast.show(
          `已请求下载 ${count} 个文件` + (count > 1 ? '，请留意浏览器的多文件下载提示' : ''),
          'info'
        );
    } finally {
      setBusy(false);
    }
  };

  const copy = async () => {
    try {
      await copyText(texts.map((t) => t.items?.[0].content).join('\n\n'));
      toast.show(`已复制 ${texts.length} 条文字`, 'success');
    } catch {
      toast.show('复制失败，请重试', 'error');
    }
  };

  function column(key: SortKey, label: string) {
    const active = sort.key === key;
    const Icon = active ? (sort.descending ? ArrowDown : ArrowUp) : ArrowUpDown;
    return (
      <button
        type="button"
        className={'sort-button sort-' + key}
        data-active={active}
        aria-label={label + '排序' + (active ? (sort.descending ? '，降序' : '，升序') : '')}
        onClick={() => setSort({ key, descending: active ? !sort.descending : key !== 'name' })}
      >
        {label}
        <Icon size={13} />
      </button>
    );
  }

  const more =
    store.hasMore && store.transfers.length > 0 ? (
      <button
        type="button"
        className="load-more"
        disabled={store.isLoadingOlder}
        onClick={() => void store.loadOlderTransfers()}
      >
        {store.isLoadingOlder
          ? '加载中…'
          : store.error
            ? '加载失败，重试'
            : store.hasFilters
              ? '加载更早的记录继续筛选'
              : '加载更早的记录'}
      </button>
    ) : null;
  return (
    <section className="records" aria-label="传输记录">
      {chosen.length ? (
        <div className="record-tools selection-tools">
          <button
            type="button"
            className="work-icon"
            aria-label="取消选择"
            title="取消选择"
            onClick={clear}
          >
            <X size={17} />
          </button>
          <strong>已选 {chosen.length} 项</strong>
          {files.length > 0 && (
            <button type="button" disabled={busy} onClick={download} aria-label="批量下载">
              <Download size={16} />
              下载{files.length !== chosen.length ? ' ' + files.length : ''}
            </button>
          )}
          {texts.length > 0 && (
            <button type="button" disabled={busy} onClick={copy} aria-label="批量复制文字">
              <Copy size={16} />
              复制{chosen.length !== texts.length ? ' ' + texts.length : ''}
            </button>
          )}
          <button
            type="button"
            className="delete-selection"
            disabled={busy}
            onClick={() => void remove(chosen)}
            aria-label="批量删除"
          >
            <Trash2 size={16} />
            删除
          </button>
        </div>
      ) : (
        <FilterTabs />
      )}

      <div className="record-table">
        <div className="record-grid record-head">
          <input
            type="checkbox"
            aria-label="全选已加载的匹配记录"
            title="全选已加载的匹配记录"
            ref={(el) => {
              if (el) el.indeterminate = chosen.length > 0 && chosen.length < available.length;
            }}
            disabled={!available.length}
            checked={!!available.length && chosen.length === available.length}
            onChange={(e) => {
              if (!e.target.checked) clear();
              else {
                setSelected(new Set(available.map((t) => t.id)));
                anchor.current = null;
              }
            }}
          />
          {column('name', '名称')}
          {column('size', '大小')}
          <span className="record-source">来源设备</span>
          {column('date', '传输时间')}
          <span className="head-actions">操作</span>
        </div>
        {rows.length > 0 ? (
          <VList ref={list} style={{ height: '100%', minHeight: 0, flex: 1 }} onScroll={onScroll}>
            {rows.map((row) => (
              <TransferItem
                key={row.id}
                transfer={row}
                device={byDevice.get(row.sourceDeviceId)}
                checked={selected.has(row.id)}
                onSelect={toggle}
                onDelete={(record) => void remove([record])}
              />
            ))}
            {more}
          </VList>
        ) : store.isLoading ? (
          <div role="status" className="work-empty">
            载入传输记录…
          </div>
        ) : store.error && !store.transfers.length ? (
          <div className="work-empty" role="alert">
            <strong>传输记录加载失败</strong>
            <button
              type="button"
              className="work-button"
              onClick={() => void store.loadTransfers()}
            >
              重新加载
            </button>
          </div>
        ) : store.hasFilters ? (
          <div className="work-empty">
            <SearchX size={28} />
            <strong>{store.hasMore ? '已加载的记录中没有匹配项' : '没有符合条件的记录'}</strong>
            <button className="work-button" type="button" onClick={() => store.resetFilters()}>
              清除筛选
            </button>
            {more}
          </div>
        ) : (
          <div className="work-empty">
            <strong>还没有传输记录</strong>
            <p>发送文件或文字后，可以在登录同一账号的设备上查看。</p>
            <button type="button" className="work-button" onClick={onPickFiles}>
              浏览文件
            </button>
          </div>
        )}
        {incoming > 0 && (
          <button type="button" className="work-button primary new-records" onClick={toTop}>
            <ChevronUp size={16} />
            {incoming} 条新记录
          </button>
        )}
      </div>
      <PreviewModal />
    </section>
  );
}

export default observer(TransferList);
