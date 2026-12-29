import { useEffect, useState } from 'react';
import ModalFrame from '../modal-frame';
import { X } from 'lucide-react';
import QRCode from 'qrcode';

interface QRCodeDialogProps {
  url: string;
  open: boolean;
  onClose: () => void;
}

function QRCodeDialog({ url, open, onClose }: QRCodeDialogProps) {
  const [qrDataUrl, setQrDataUrl] = useState<string | null>(null);

  useEffect(() => {
    if (!open || !url) {
      setQrDataUrl(null);
      return;
    }
    QRCode.toDataURL(url, {
      width: 240,
      margin: 2,
      color: { dark: '#2C2C2C', light: '#FFFFFF' },
    })
      .then(setQrDataUrl)
      .catch(() => setQrDataUrl(null));
  }, [open, url]);

  if (!open) return null;

  return (
    <ModalFrame label="二维码" onClose={onClose} className="centered">
      <div className="bg-[var(--bg-elevated)] rounded-2xl shadow-xl max-w-sm w-full max-h-[calc(100dvh-2rem)] flex flex-col overflow-hidden p-6">
        <div className="flex items-center justify-between mb-5 shrink-0">
          <h3 className="text-lg font-medium text-[var(--text-primary)]">二维码</h3>
          <button
            aria-label="关闭二维码"
            onClick={onClose}
            className="p-2 hover:bg-[var(--bg-surface)] rounded-lg transition-colors"
          >
            <X size={20} className="text-[var(--text-muted)]" />
          </button>
        </div>

        <div className="flex justify-center mb-5 shrink-0">
          {qrDataUrl ? (
            <img src={qrDataUrl} alt="QR Code" className="rounded-xl" />
          ) : (
            <div className="w-[240px] h-[240px] bg-[var(--bg-surface)] rounded-xl animate-pulse" />
          )}
        </div>

        <div className="bg-[var(--bg-surface)] rounded-xl p-3 mb-4 min-h-0 flex-1 overflow-y-auto overscroll-contain">
          <p className="text-xs text-[var(--text-muted)] break-all leading-relaxed">{url}</p>
        </div>

        <button
          onClick={onClose}
          className="w-full shrink-0 px-4 py-2.5 bg-[var(--primary)] text-[var(--on-primary)] rounded-xl hover:bg-[var(--primary)]/90 transition-colors"
        >
          关闭
        </button>
      </div>
    </ModalFrame>
  );
}

export { QRCodeDialog };
