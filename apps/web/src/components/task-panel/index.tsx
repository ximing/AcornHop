import { useEffect, useRef } from 'react';
import { observer, useService } from '@rabjs/react';
import { ArrowDownToLine, ArrowUpFromLine, RotateCcw, X } from 'lucide-react';
import { HomeService } from '../../pages/home/home.service';
import { transferTime } from '../../pages/home/transfer-view';
import { fileKind } from '../../lib/file-kind';
import { formatSize } from '../../lib/format-size';
import FileIcon from '../file-icon';

function TaskPanel({ onClose }: { onClose: () => void }) {
  const store = useService(HomeService);
  const ref = useRef<HTMLDialogElement>(null);
  const active = store.uploadingFiles.filter(
    (f) => f.status === 'pending' || f.status === 'uploading' || f.status === 'failed'
  );
  useEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => dialog.close();
  }, []);

  return (
    <dialog
      className="task-panel"
      aria-label="传输任务"
      ref={ref}
      onCancel={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <div className="task-inner">
        <header>
          <h2>传输任务</h2>
          <button type="button" className="work-icon" aria-label="关闭传输任务" onClick={onClose}>
            <X size={19} />
          </button>
        </header>
        <section>
          {active.length > 0 && <h3>上传中与待处理</h3>}
          {active.map((file) => {
            const failed = file.status === 'failed';
            return (
              <div className="task-row" key={file.id}>
                <FileIcon kind={fileKind(file.name, file.type)} size={34} />
                <div>
                  <strong title={file.name}>{file.name}</strong>
                  <small>
                    {failed
                      ? '上传失败'
                      : file.status === 'pending'
                        ? '等待上传'
                        : '上传中 · ' + Math.round(file.progress) + '%'}{' '}
                    · {formatSize(file.size)}
                  </small>
                  {!failed && <progress value={file.progress} max={100} />}
                </div>
                {failed && (
                  <button
                    className="work-icon"
                    type="button"
                    aria-label="重试上传"
                    title="重试上传"
                    onClick={() => void store.retryUpload(file.id)}
                  >
                    <RotateCcw size={16} />
                  </button>
                )}
                <button
                  className="work-icon"
                  type="button"
                  aria-label={failed ? '移除任务' : '取消上传'}
                  title={failed ? '移除任务' : '取消上传'}
                  onClick={() =>
                    void (failed ? store.discardFailedUpload(file.id) : store.cancelUpload(file.id))
                  }
                >
                  <X size={16} />
                </button>
              </div>
            );
          })}
          {store.activity.length > 0 && (
            <>
              <h3>
                本次会话
                <button
                  type="button"
                  onClick={() => {
                    store.activity = [];
                  }}
                >
                  清空记录
                </button>
              </h3>
              {store.activity.map((item) => (
                <div className="task-row" key={item.id}>
                  <FileIcon kind={fileKind(item.name, item.type)} size={34} />
                  <div>
                    <strong title={item.name}>{item.name}</strong>
                    <small>
                      {item.direction === 'upload' ? (
                        <ArrowUpFromLine size={13} />
                      ) : (
                        <ArrowDownToLine size={13} />
                      )}
                      {item.direction === 'upload' ? '上传完成' : '已请求下载'} ·{' '}
                      {formatSize(item.size)} · {transferTime(item.time)}
                    </small>
                  </div>
                  <button
                    className="work-icon"
                    type="button"
                    title="移除记录"
                    aria-label="移除记录"
                    onClick={() => {
                      store.activity = store.activity.filter((a) => a.id !== item.id);
                    }}
                  >
                    <X size={16} />
                  </button>
                </div>
              ))}
            </>
          )}
          {!active.length && !store.activity.length && (
            <div className="work-empty">
              <img src="/mascot-hop.webp" alt="" />
              <strong>暂无传输任务</strong>
              <p>本次打开页面后的上传和下载会显示在这里。</p>
            </div>
          )}
        </section>
      </div>
    </dialog>
  );
}

export default observer(TaskPanel);
