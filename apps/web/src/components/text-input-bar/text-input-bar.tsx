import { useState } from 'react';
import { observer, useService } from '@rabjs/react';
import { FileUp, FolderOpen, LoaderCircle, SendHorizontal } from 'lucide-react';
import { MAX_INLINE_BYTES } from '../../pages/home/drop-files';
import { HomeService } from '../../pages/home/home.service';
import { ToastService } from '../toast/toast.service';

interface TextInputBarProps {
  onPickFiles: () => void;
  onPickFolder: () => void;
  onPasteFiles: (files: File[]) => void;
}

const modifier = /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘' : 'Ctrl + ';
const supportsFolder = 'webkitdirectory' in document.createElement('input');

export const TextInputBar = observer(function TextInputBar({
  onPickFiles,
  onPickFolder,
  onPasteFiles,
}: TextInputBarProps) {
  const store = useService(HomeService);
  const toast = useService(ToastService);
  const [sending, setSending] = useState(false);
  const asFile = new Blob([store.draft.trim()]).size > MAX_INLINE_BYTES;

  async function send() {
    const draft = store.draft;
    if (!draft.trim() || sending) return;
    setSending(true);
    try {
      await store.sendText(draft.trim());
      if (store.draft === draft) store.draft = '';
    } catch {
      toast.show('发送失败，请重试', 'error');
    } finally {
      setSending(false);
    }
  }

  return (
    <section className="send-area" aria-label="发送内容">
      <div className="pick-zone">
        <img src="/mascot-hop.webp" alt="" draggable={false} />
        <div>
          <h2>拖放文件到这里</h2>
          <div className="pick-buttons">
            <button type="button" className="work-button primary" onClick={onPickFiles}>
              <FileUp size={17} />
              选择文件
            </button>
            {supportsFolder && (
              <button
                type="button"
                className="work-button"
                onClick={onPickFolder}
                title="发送文件夹内的文件"
              >
                <FolderOpen size={17} />
                文件夹
              </button>
            )}
          </div>
        </div>
      </div>
      <div className="send-text">
        <textarea
          aria-label="输入要发送的文字"
          placeholder="输入文字或粘贴链接，发送到其他设备…"
          value={store.draft}
          onChange={(event) => {
            store.draft = event.target.value;
          }}
          onPaste={(event) => {
            if (!event.clipboardData.files.length) return;
            event.preventDefault();
            onPasteFiles(Array.from(event.clipboardData.files));
          }}
          onKeyDown={(event) => {
            if (
              event.key === 'Enter' &&
              (event.metaKey || event.ctrlKey) &&
              !event.nativeEvent.isComposing
            ) {
              event.preventDefault();
              void send();
            }
          }}
        />
        <footer>
          <span className="send-shortcut">
            <kbd>{modifier}Enter</kbd> 发送
          </span>
          <button
            type="button"
            className="work-button primary"
            disabled={!store.draft.trim() || sending}
            onClick={send}
          >
            {sending ? (
              <LoaderCircle size={16} className="animate-spin" />
            ) : (
              <SendHorizontal size={16} />
            )}
            {sending ? '发送中' : asFile ? '发送为 TXT' : '发送'}
          </button>
        </footer>
      </div>
    </section>
  );
});
