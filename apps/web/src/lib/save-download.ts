import { getZenBridge } from './zen-bridge';

export interface SaveDownloadTarget {
  id: string;
  originalFileName?: string | null;
  inlineText?: string;
}

const inFlight = new Set<string>();

function basename(fileName: string): string {
  const base = fileName.split(/[/\\]/).pop()?.trim();
  return base && base !== '.' && base !== '..' ? base : 'download';
}

/**
 * Open a presigned URL that already sends `Content-Disposition: attachment`.
 * Fetching it into a blob and clicking `<a download>` does nothing in Safari
 * and the Mac webview, and it also fails when object storage has no CORS.
 */
export function saveWithAttachmentUrl(url: string, fileName: string): void {
  const bridge = getZenBridge();
  const desktop = Boolean(bridge.isDesktop || bridge.isElectron);
  if (desktop && !url.startsWith('blob:')) {
    // Keep the app page in place. The desktop shell saves this attachment.
    const iframe = document.createElement('iframe');
    iframe.title = fileName;
    iframe.setAttribute('aria-hidden', 'true');
    iframe.style.cssText = 'position:fixed;left:-9999px;width:1px;height:1px;border:0';
    iframe.src = url;
    document.body.appendChild(iframe);
    window.setTimeout(() => iframe.remove(), 120_000);
    return;
  }

  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = fileName;
  anchor.rel = 'noopener';
  document.body.appendChild(anchor);
  anchor.click();
  document.body.removeChild(anchor);
}

export async function downloadTransferFile(
  transfer: SaveDownloadTarget,
  getUrl: (id: string) => Promise<string>,
  notify: (message: string, type: 'success' | 'error') => void,
  save: (url: string, fileName: string) => void = saveWithAttachmentUrl
): Promise<'requested' | 'failed' | 'pending'> {
  if (inFlight.has(transfer.id)) return 'pending';
  inFlight.add(transfer.id);
  let localUrl: string | undefined;
  try {
    // Small text files and messages are stored inline and have no S3 attachment.
    if (transfer.inlineText !== undefined) {
      localUrl = URL.createObjectURL(
        new Blob([transfer.inlineText], { type: 'text/plain;charset=utf-8' })
      );
    }
    const url = localUrl ?? (await getUrl(transfer.id));
    if (!url) throw new Error('missing download url');
    save(url, basename(transfer.originalFileName || 'download'));
    return 'requested';
  } catch (error) {
    console.error('Download failed:', error);
    notify('下载失败，请重试', 'error');
    return 'failed';
  } finally {
    if (localUrl) {
      const url = localUrl;
      setTimeout(() => URL.revokeObjectURL(url), 30_000);
    }
    inFlight.delete(transfer.id);
  }
}
