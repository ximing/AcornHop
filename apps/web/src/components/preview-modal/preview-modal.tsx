import { useEffect, useState } from 'react';
import { observer, useService, bindServices } from '@rabjs/react';
import { Copy, Download, FileText, LoaderCircle, X } from 'lucide-react';
import { HomeService } from '../../pages/home/home.service';
import { ApiService } from '../../services/api.service';
import FileIcon from '../file-icon';
import ModalFrame from '../modal-frame';
import { copyText } from '../../lib/copy-text';
import { fileKind, hasTextFileName } from '../../lib/file-kind';
import { formatSize } from '../../lib/format-size';

const PreviewModal = observer(() => {
  const homeService = useService(HomeService);
  const apiService = useService(ApiService);
  const transfer = homeService.previewTransfer;
  const [url, setUrl] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);
  const [copyStatus, setCopyStatus] = useState('复制');

  const firstItem = transfer?.items?.[0];
  const fileName = transfer?.originalFileName || firstItem?.name;
  const kind = fileKind(fileName || '', firstItem?.mimeType, transfer?.contentType);
  const isText = firstItem?.type === 'text';
  const media = kind === 'audio' || kind === 'video';
  const pdf = kind === 'pdf' && navigator.pdfViewerEnabled;
  const canPreview = !isText && (kind === 'image' || !!pdf || media);

  useEffect(() => {
    setUrl(null);
    setFailed(false);
    setCopyStatus('复制');
    if (!transfer || !canPreview) return;
    const controller = new AbortController();
    let localUrl: string | undefined;
    const load = async () => {
      if (media) {
        // Let the native player request ranges when the user seeks.
        const link = await apiService.getTransferDownloadUrl(transfer.id);
        if (!controller.signal.aborted) setUrl(link);
        return;
      }
      const blob = await apiService.getTransferFile(transfer.id, controller.signal);
      if (pdf && (await blob.slice(0, 5).text()) !== '%PDF-') throw new Error('Invalid PDF');
      if (controller.signal.aborted) return;
      localUrl = URL.createObjectURL(pdf ? blob.slice(0, blob.size, 'application/pdf') : blob);
      setUrl(localUrl);
    };
    void load().catch(() => {
      if (!controller.signal.aborted) setFailed(true);
    });
    return () => {
      controller.abort();
      if (localUrl) URL.revokeObjectURL(localUrl);
    };
  }, [apiService, transfer?.id, canPreview, media, pdf]);

  if (!transfer) return null;
  const handleClose = () => homeService.setPreviewTransfer(null);
  const isMessage = isText && !hasTextFileName(fileName);
  const name = isMessage ? '文字消息' : fileName || '文件预览';

  return (
    <ModalFrame label={name} onClose={handleClose} className="centered">
      <div
        className={
          'flex max-h-[90dvh] w-full flex-col overflow-hidden rounded-[20px] border border-[var(--border-subtle)] bg-[var(--bg-surface)] shadow-[0_28px_80px_-24px_rgba(0,0,0,0.38)] ' +
          (pdf || kind === 'video' ? 'max-w-[960px]' : 'max-w-[640px]')
        }
      >
        <div className="flex shrink-0 items-center gap-3 border-b border-[var(--border-subtle)] px-5 py-4">
          {isMessage ? (
            <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[12px] bg-[var(--bg-elevated)] text-[var(--text-secondary)]">
              <FileText size={19} strokeWidth={1.7} />
            </div>
          ) : (
            <FileIcon kind={kind} className="shrink-0" />
          )}
          <div className="min-w-0 flex-1">
            <h3
              id="transfer-preview-title"
              className="truncate text-[15px] font-medium text-[var(--text-primary)]"
            >
              {name}
            </h3>
            <p className="mt-0.5 text-[11px] text-[var(--text-secondary)]">
              {formatSize(transfer.totalSize)}
            </p>
          </div>
          <button
            type="button"
            onClick={handleClose}
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[10px] text-[var(--text-secondary)] transition-colors hover:bg-[var(--bg-elevated)] hover:text-[var(--text-primary)]"
            aria-label="关闭预览"
          >
            <X size={18} />
          </button>
        </div>

        <div className="min-h-0 flex-1 overflow-y-auto p-5">
          {isText ? (
            <div className="max-h-[52vh] overflow-y-auto rounded-[14px] bg-[var(--bg-primary)] p-5">
              <pre className="whitespace-pre-wrap break-words font-sans text-sm leading-7 text-[var(--text-primary)]">
                {firstItem?.content}
              </pre>
            </div>
          ) : !failed && url && pdf ? (
            <iframe className="w-full h-[65dvh] rounded-lg" title={name} src={url} />
          ) : !failed && url && kind === 'video' ? (
            <video
              aria-label={name}
              controls
              playsInline
              preload="metadata"
              src={url}
              className="max-h-[64dvh] w-full rounded-lg bg-black"
              onError={() => setFailed(true)}
            />
          ) : !failed && url && kind === 'audio' ? (
            <audio
              aria-label={name}
              controls
              preload="metadata"
              src={url}
              className="my-6 w-full"
              onError={() => setFailed(true)}
            />
          ) : !failed && url ? (
            <div className="flex min-h-[240px] items-center justify-center rounded-[14px] bg-[var(--bg-primary)] p-4">
              <img
                src={url}
                alt={name}
                onError={() => setFailed(true)}
                className="max-h-[52vh] max-w-full rounded-[10px] object-contain"
              />
            </div>
          ) : canPreview && !failed ? (
            <div className="flex min-h-[260px] items-center justify-center rounded-[14px] bg-[var(--bg-primary)]">
              <LoaderCircle size={24} className="animate-spin text-[var(--text-secondary)]" />
            </div>
          ) : (
            <div className="flex min-h-[260px] flex-col items-center justify-center rounded-[14px] bg-[var(--bg-primary)] px-6 text-center">
              <FileIcon kind={kind} size={72} className="mb-4" />
              <p className="max-w-full truncate text-sm font-medium text-[var(--text-primary)]">
                {name}
              </p>
              <p className="mt-1.5 text-xs text-[var(--text-secondary)]">
                {failed ? '预览加载失败，可以下载后查看' : '此文件暂不支持在线预览'}
              </p>
            </div>
          )}
        </div>

        <div className="flex shrink-0 items-center justify-end gap-2 border-t border-[var(--border-subtle)] px-5 py-4">
          <button
            type="button"
            onClick={handleClose}
            className="h-10 rounded-[11px] px-4 text-[13px] font-medium text-[var(--text-secondary)] transition-colors hover:bg-[var(--bg-elevated)] hover:text-[var(--text-primary)]"
          >
            关闭
          </button>
          {isText && firstItem.content && (
            <button
              type="button"
              className="work-button"
              onClick={() => {
                void copyText(firstItem.content!)
                  .then(() => setCopyStatus('已复制'))
                  .catch(() => setCopyStatus('复制失败'));
              }}
            >
              <Copy size={16} /> {copyStatus}
            </button>
          )}
          <button
            type="button"
            onClick={() => void homeService.download(transfer)}
            className="inline-flex h-10 items-center justify-center gap-2 rounded-[11px] bg-[var(--primary)] px-4 text-[13px] font-medium text-[var(--on-primary)] transition-colors hover:bg-[var(--primary-hover)]"
          >
            <Download size={16} />
            下载
          </button>
        </div>
      </div>
    </ModalFrame>
  );
});

export default bindServices(PreviewModal, []);
export { PreviewModal };
