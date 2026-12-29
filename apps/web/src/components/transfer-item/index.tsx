import { useCallback, useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import DeviceIcon from '../device-icon';
import { copyText, copyTextFromPromise } from '../../lib/copy-text';
import {
  isMessage,
  transferTime,
  transferSize,
  transferLabel,
} from '../../pages/home/transfer-view';
import type { Device } from '@zen-send/shared';
import { observer, useService } from '@rabjs/react';
import {
  Check,
  AlignLeft,
  ChevronsUpDown,
  Copy,
  Download,
  Link,
  MoreHorizontal,
  QrCode,
  RotateCcw,
  Trash2,
  X,
} from 'lucide-react';
import { ApiService } from '../../services/api.service';
import { HomeService } from '../../pages/home/home.service';
import { ToastService } from '../toast/toast.service';
import { QRCodeDialog } from '../qr-code-dialog';
import FileIcon from '../file-icon';
import { fileKind } from '../../lib/file-kind';
import { formatSize } from '../../lib/format-size';
import type { TransferSession } from '@zen-send/shared';

function formatBytePair(uploaded: number, total: number): string {
  const divisor =
    total < 1024
      ? 1
      : total < 1024 * 1024
        ? 1024
        : total < 1024 * 1024 * 1024
          ? 1024 * 1024
          : 1024 * 1024 * 1024;
  const unit =
    divisor === 1 ? 'B' : divisor === 1024 ? 'KB' : divisor === 1024 * 1024 ? 'MB' : 'GB';
  if (unit === 'B') return `${Math.round(uploaded)} / ${Math.round(total)} B`;
  return `${(uploaded / divisor).toFixed(1)} / ${(total / divisor).toFixed(1)} ${unit}`;
}

const iconButtonClass = 'work-icon';

interface MoreAction {
  label: string;
  icon: ReactNode;
  onClick: () => void;
  danger?: boolean;
}

function MoreMenu({ actions, label }: { actions: MoreAction[]; label: string }) {
  const [isOpen, setIsOpen] = useState(false);
  const [menuStyle, setMenuStyle] = useState<{ top: number; left: number } | null>(null);
  const buttonRef = useRef<HTMLButtonElement>(null);
  const menuRef = useRef<HTMLDivElement>(null);

  const updatePosition = useCallback(() => {
    const button = buttonRef.current;
    const menu = menuRef.current;
    if (!button) return;
    const rect = button.getBoundingClientRect();
    const menuWidth = menu?.offsetWidth ?? 160;
    const menuHeight = menu?.offsetHeight ?? actions.length * 36 + 12;
    const spaceBelow = window.innerHeight - rect.bottom;
    const openUp = spaceBelow < menuHeight + 8 && rect.top > spaceBelow;
    const top = openUp ? Math.max(8, rect.top - menuHeight - 6) : rect.bottom + 6;
    const left = Math.min(Math.max(8, rect.right - menuWidth), window.innerWidth - menuWidth - 8);
    setMenuStyle({ top, left });
  }, [actions.length]);

  useLayoutEffect(() => {
    if (!isOpen) return;
    updatePosition();
    menuRef.current?.querySelector('button')?.focus({ preventScroll: true });
  }, [isOpen, updatePosition]);

  useEffect(() => {
    if (!isOpen) return;

    const handlePointerDown = (event: MouseEvent) => {
      const target = event.target as Node;
      if (buttonRef.current?.contains(target) || menuRef.current?.contains(target)) return;
      setIsOpen(false);
    };
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        setIsOpen(false);
        buttonRef.current?.focus();
      }
    };
    const handleScroll = () => {
      if (!buttonRef.current) {
        setIsOpen(false);
        return;
      }
      updatePosition();
    };

    document.addEventListener('mousedown', handlePointerDown);
    document.addEventListener('keydown', handleKeyDown);
    window.addEventListener('resize', updatePosition);
    window.addEventListener('scroll', handleScroll, true);
    return () => {
      document.removeEventListener('mousedown', handlePointerDown);
      document.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('resize', updatePosition);
      window.removeEventListener('scroll', handleScroll, true);
    };
  }, [isOpen, updatePosition]);

  return (
    <div className="relative shrink-0">
      <button
        ref={buttonRef}
        type="button"
        className={iconButtonClass}
        aria-label={label}
        title={label}
        aria-haspopup="menu"
        aria-expanded={isOpen}
        onClick={() => {
          if (isOpen) {
            setIsOpen(false);
            return;
          }
          updatePosition();
          setIsOpen(true);
        }}
      >
        <MoreHorizontal size={17} />
      </button>

      {isOpen &&
        createPortal(
          <div
            ref={menuRef}
            role="menu"
            onKeyDown={(event) => {
              if (event.key === 'Tab') {
                buttonRef.current?.focus();
                setIsOpen(false);
              }
              if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
              event.preventDefault();
              const items = Array.from(event.currentTarget.querySelectorAll('button'));
              const index = items.findIndex((btn) => btn === document.activeElement);
              items[
                (index + (event.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length
              ]?.focus();
            }}
            style={{ top: menuStyle?.top ?? -9999, left: menuStyle?.left ?? 0 }}
            className="fixed z-[220] w-40 rounded-[12px] border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-1.5 shadow-[0_16px_40px_-16px_rgba(0,0,0,0.3)]"
          >
            {actions.map((action) => (
              <button
                key={action.label}
                type="button"
                role="menuitem"
                className={`flex h-9 w-full items-center gap-2.5 rounded-[8px] px-2.5 text-left text-xs transition-colors ${
                  action.danger
                    ? 'text-[var(--color-error)] hover:bg-[var(--bg-elevated)]'
                    : 'text-[var(--text-primary)] hover:bg-[var(--bg-elevated)]'
                }`}
                onClick={() => {
                  setIsOpen(false);
                  buttonRef.current?.focus({ preventScroll: true });
                  action.onClick();
                }}
              >
                {action.icon}
                {action.label}
              </button>
            ))}
          </div>,
          document.body
        )}
    </div>
  );
}

interface TransferItemProps {
  transfer: TransferSession;
  device?: Device;
  checked: boolean;
  onSelect: (id: string, shift: boolean) => void;
  onDelete: (transfer: TransferSession) => void;
}

function TransferItemInner({ transfer, device, checked, onSelect, onDelete }: TransferItemProps) {
  const apiService = useService(ApiService);
  const homeService = useService(HomeService);
  const toastService = useService(ToastService);
  const [thumbnailUrl, setThumbnailUrl] = useState<string | null>(null);
  const [isExpanded, setIsExpanded] = useState(false);
  const [isOverflow, setIsOverflow] = useState(false);
  const [copied, setCopied] = useState(false);
  const [qrDialogOpen, setQrDialogOpen] = useState(false);
  const [qrCodeUrl, setQrCodeUrl] = useState('');
  const contentAreaRef = useRef<HTMLDivElement>(null);
  const copyTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const firstItem = transfer.items?.[0];
  const isText = firstItem?.type === 'text';
  const fileName = transfer.originalFileName || firstItem?.name;
  const name = fileName || '文件';
  const kind = fileKind(name, firstItem?.mimeType, transfer.contentType);
  const isImage = !isText && kind === 'image';
  const size = formatSize(transferSize(transfer));
  const absoluteTime = transferTime(transfer.createdAt);

  const uploadingFile = homeService.uploadingFiles.find(
    (file) => file.id === transfer.id || file.sessionId === transfer.id
  );
  const isUploading = uploadingFile?.status === 'pending' || uploadingFile?.status === 'uploading';
  const isFailed = uploadingFile?.status === 'failed';

  useEffect(() => {
    return () => {
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  useEffect(() => {
    if (!isImage || !firstItem?.id || isUploading || isFailed) {
      setThumbnailUrl(null);
      return;
    }

    let revoked = false;

    if (firstItem.storageType === 's3') {
      apiService
        .getTransferDownloadUrl(transfer.id)
        .then((url) => {
          if (!revoked) setThumbnailUrl(url);
        })
        .catch(() => {
          if (!revoked) setThumbnailUrl(null);
        });
    } else if (firstItem.storageType === 'db' && firstItem.content) {
      if (firstItem.content.startsWith('data:image') || firstItem.content.startsWith('http')) {
        setThumbnailUrl(firstItem.content);
      }
    }

    return () => {
      revoked = true;
    };
  }, [isImage, firstItem, transfer.id, apiService, isUploading, isFailed]);

  useEffect(() => {
    if (!isText || !firstItem?.content || isExpanded || !contentAreaRef.current) return;

    const element = contentAreaRef.current;
    const measure = () => setIsOverflow(element.scrollHeight > element.clientHeight + 1);
    measure();
    const resizeObserver = new ResizeObserver(measure);
    resizeObserver.observe(element);
    return () => resizeObserver.disconnect();
  }, [isText, firstItem?.content, isExpanded]);

  const handleCopyText = async () => {
    if (!firstItem?.content) return;
    try {
      await copyText(firstItem.content);
      setCopied(true);
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
      copyTimerRef.current = setTimeout(() => setCopied(false), 1600);
      toastService.show('已复制到剪贴板', 'success');
    } catch {
      toastService.show('复制失败，请重试', 'error');
    }
  };

  const handleCopyLink = () => {
    if (firstItem?.storageType !== 's3') return;
    copyTextFromPromise(() =>
      apiService.getTransferExternalLink(transfer.id).then((result) => result.url)
    )
      .then(() => toastService.show('链接已复制', 'success'))
      .catch(() => toastService.show('复制链接失败', 'error'));
  };

  const handleQrCode = async () => {
    try {
      if (firstItem?.storageType === 's3') {
        const { url } = await apiService.getTransferExternalLink(transfer.id);
        setQrCodeUrl(url);
      } else {
        const content = firstItem?.content;
        if (!content || new TextEncoder().encode(content).length > 2300) {
          toastService.show('文字为空或过长，无法生成二维码', 'error');
          return;
        }
        setQrCodeUrl(content);
      }
      setQrDialogOpen(true);
    } catch {
      toastService.show('生成二维码失败', 'error');
    }
  };

  const message = isMessage(transfer);
  const label = transferLabel(transfer);
  const ready = transfer.status === 'completed' && !isUploading && !isFailed;
  const web =
    transfer.sourceDeviceId === 'web-device' || transfer.sourceDeviceId?.startsWith('web-');
  const source = device?.name || (web ? 'Web 浏览器' : '未知设备');
  const canLink = firstItem?.storageType === 's3';
  return (
    <>
      <article className="record-grid record-row" data-selected={checked}>
        <input
          type="checkbox"
          aria-label={'选择 ' + label.slice(0, 60)}
          checked={checked}
          disabled={!ready}
          onChange={(e) => onSelect(transfer.id, (e.nativeEvent as MouseEvent).shiftKey)}
        />
        <button
          type="button"
          disabled={!ready}
          className="record-file"
          title={label.slice(0, 200)}
          aria-label={message ? '预览文字' : '预览文件 ' + name}
          onClick={() => homeService.setPreviewTransfer(transfer)}
        >
          <span className="record-thumb">
            {message ? (
              <span className="message-mark">
                <AlignLeft size={20} />
              </span>
            ) : isImage && thumbnailUrl ? (
              <img
                alt=""
                src={thumbnailUrl}
                draggable={false}
                onError={() => setThumbnailUrl(null)}
              />
            ) : (
              <FileIcon kind={kind} size={36} />
            )}
          </span>
          <div className="record-title">
            {!message && <strong>{name}</strong>}
            {isText && (
              <div
                ref={contentAreaRef}
                className={(isExpanded ? 'expanded ' : '') + (message ? 'message' : 'snippet')}
              >
                {firstItem?.content || '文字'}
              </div>
            )}
            {isUploading && uploadingFile ? (
              <div className="record-progress">
                <span>
                  {uploadingFile.status === 'pending' ? '等待上传' : '正在上传'} ·{' '}
                  {Math.round(uploadingFile.progress)}%
                </span>
                <span>
                  {formatBytePair(uploadingFile.uploadedBytes ?? 0, uploadingFile.size)}
                  {uploadingFile.speed ? ' · ' + formatSize(uploadingFile.speed) + '/s' : ''}
                </span>
                <progress value={uploadingFile.progress} max={100} />
              </div>
            ) : isFailed ? (
              <small className="task-error" title={uploadingFile?.error}>
                上传失败 · {size}
              </small>
            ) : !ready ? (
              <small>
                {transfer.status === 'expired'
                  ? '已过期'
                  : transfer.status === 'failed'
                    ? '传输失败'
                    : '等待传输完成'}
              </small>
            ) : (
              <small className="compact-meta">
                {size} · {absoluteTime}
              </small>
            )}
          </div>
        </button>
        <span className="record-size">{size}</span>
        <span className="record-source" title={source}>
          <DeviceIcon type={device?.type || (web ? 'web' : undefined)} />
          <span>{source}</span>
        </span>
        <time className="record-date">{absoluteTime}</time>
        <div className="record-actions">
          {isUploading && uploadingFile ? (
            <button
              type="button"
              title="取消上传"
              aria-label="取消上传"
              className="work-icon"
              onClick={() => void homeService.cancelUpload(uploadingFile.id)}
            >
              <X size={16} />
            </button>
          ) : isFailed && uploadingFile ? (
            <>
              <button
                type="button"
                className="work-icon"
                aria-label="重试"
                title="重试"
                onClick={() => void homeService.retryUpload(uploadingFile.id)}
              >
                <RotateCcw size={16} />
              </button>
              <button
                type="button"
                title="删除失败记录"
                aria-label="删除失败记录"
                className="work-icon"
                onClick={() => void homeService.discardFailedUpload(uploadingFile.id)}
              >
                <Trash2 size={16} />
              </button>
            </>
          ) : (
            <>
              {ready && isText && isOverflow && (
                <button
                  type="button"
                  className="work-icon"
                  aria-label={isExpanded ? '收起内容' : '展开全部'}
                  title={isExpanded ? '收起内容' : '展开全部'}
                  onClick={() => setIsExpanded(!isExpanded)}
                >
                  <ChevronsUpDown size={16} />
                </button>
              )}
              {ready && canLink && !isText && (
                <button
                  type="button"
                  className="work-icon quick-link"
                  aria-label={'复制下载链接 ' + name}
                  title="复制下载链接"
                  onClick={handleCopyLink}
                >
                  <Link size={16} />
                </button>
              )}
              {ready &&
                (isText ? (
                  <button
                    type="button"
                    className="work-icon"
                    title="复制文字"
                    aria-label="复制文字"
                    onClick={handleCopyText}
                  >
                    {copied ? <Check size={16} /> : <Copy size={16} />}
                  </button>
                ) : (
                  <button
                    type="button"
                    className="work-icon"
                    title="下载文件"
                    aria-label={'下载文件 ' + name}
                    onClick={() => void homeService.download(transfer)}
                  >
                    <Download size={17} />
                  </button>
                ))}
              <MoreMenu
                label={isText ? '文字记录更多操作' : '文件记录更多操作'}
                actions={[
                  ...(ready && canLink
                    ? [{ label: '复制下载链接', icon: <Link size={15} />, onClick: handleCopyLink }]
                    : []),
                  ...(ready && isText
                    ? [
                        {
                          label: '下载',
                          icon: <Download size={15} />,
                          onClick: () => void homeService.download(transfer),
                        },
                      ]
                    : []),
                  ...(ready
                    ? [{ label: '生成二维码', icon: <QrCode size={15} />, onClick: handleQrCode }]
                    : []),
                  {
                    label: '删除记录',
                    icon: <Trash2 size={15} />,
                    onClick: () => onDelete(transfer),
                    danger: true,
                  },
                ]}
              />
            </>
          )}
        </div>
      </article>
      <QRCodeDialog url={qrCodeUrl} open={qrDialogOpen} onClose={() => setQrDialogOpen(false)} />
    </>
  );
}

export default observer(TransferItemInner);
