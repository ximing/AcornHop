import { useEffect, useRef } from 'react';
import { observer, useService } from '@rabjs/react';
import { ToastService } from './toast.service';

const ToastContent = observer(() => {
  const service = useService(ToastService);

  const dialog = useRef<HTMLDialogElement>(null);
  const confirm = service.confirmDialog;
  useEffect(() => {
    const node = dialog.current;
    if (!node || !confirm) return;
    node.showModal();
    return () => node.close();
  }, [confirm]);

  return (
    <>
      {/* Toast Notifications */}
      {service.toasts.length > 0 && (
        <div
          role="status"
          className="fixed bottom-6 right-6 z-[320] flex max-w-[90vw] flex-col gap-3"
        >
          {service.toasts.map((toast) => (
            <div
              key={toast.id}
              className={`px-4 py-3 rounded-xl shadow-lg text-sm flex items-center gap-3 bg-[var(--bg-surface)] text-[var(--text-primary)]`}
            >
              <div
                className={`w-1 h-4 rounded-full
                  ${
                    toast.type === 'success'
                      ? 'bg-[var(--accent)]'
                      : toast.type === 'error'
                        ? 'bg-[var(--color-error)]'
                        : toast.type === 'warning'
                          ? 'bg-[var(--color-warning)]'
                          : 'bg-[var(--color-info)]'
                  }`}
              />
              {toast.message}
            </div>
          ))}
        </div>
      )}

      {/* Confirm Dialog */}
      {confirm && (
        <dialog
          ref={dialog}
          className="work-confirm"
          aria-label={confirm.confirmLabel + '确认'}
          onCancel={confirm.onCancel}
          onClick={(event) => {
            if (event.target === event.currentTarget) confirm.onCancel();
          }}
        >
          <div>
            <p>{confirm.message}</p>
            <footer>
              <button type="button" className="work-button" onClick={confirm.onCancel}>
                取消
              </button>
              <button
                type="button"
                className={
                  'work-button ' + (confirm.confirmLabel === '删除' ? 'danger' : 'primary')
                }
                onClick={confirm.onConfirm}
              >
                {confirm.confirmLabel}
              </button>
            </footer>
          </div>
        </dialog>
      )}
    </>
  );
});

export default ToastContent;
