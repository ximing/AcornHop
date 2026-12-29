import { useEffect, useRef } from 'react';
import { observer, useService } from '@rabjs/react';
import { useLocation } from 'react-router-dom';
import { ArrowDownUp, Menu, Search, X } from 'lucide-react';
import { SocketService } from '../../services/socket.service';
import { HomeService } from '../../pages/home/home.service';
import BrandLogo from '../brand-logo';

interface Props {
  home: boolean;
  onMenuPress?: () => void;
  onTasks: () => void;
}

function Header({ home, onMenuPress, onTasks }: Props) {
  const socket = useService(SocketService);
  const store = useService(HomeService);
  const input = useRef<HTMLInputElement>(null);
  const location = useLocation();
  const count = store.uploadingFiles.filter(
    (file) => file.status === 'uploading' || file.status === 'pending'
  ).length;
  useEffect(() => {
    if (!home) return;
    if (location.pathname === '/search') input.current?.focus();
    const focusSearch = (event: KeyboardEvent) => {
      if (
        event.key !== '/' ||
        event.metaKey ||
        event.ctrlKey ||
        event.altKey ||
        event.isComposing ||
        (event.target instanceof Element &&
          event.target.closest('input,textarea,select,[contenteditable=true]')) ||
        document.querySelector('dialog[open],[role="dialog"]:not([aria-hidden="true"]),[role=menu]')
      )
        return;
      event.preventDefault();
      input.current?.focus();
      input.current?.select();
    };
    window.addEventListener('keydown', focusSearch);
    return () => window.removeEventListener('keydown', focusSearch);
  }, [home, location.pathname]);

  return (
    <header className="work-header">
      {onMenuPress ? (
        <button type="button" className="work-icon" aria-label="打开菜单" onClick={onMenuPress}>
          <Menu size={21} />
        </button>
      ) : (
        <div className="page-heading">
          <h1>文件传输</h1>
          <span className={socket.isConnected ? 'online' : ''}>
            {socket.isConnected ? '已连接' : '未连接'}
          </span>
        </div>
      )}
      {onMenuPress && !home && (
        <div className="mobile-brand">
          <BrandLogo size={28} />
          搬栗鼠
        </div>
      )}
      {home && (
        <label className="work-search">
          <Search size={17} />
          <input
            ref={input}
            type="text"
            value={store.searchQuery}
            onChange={(e) => store.setSearchQuery(e.target.value)}
            aria-label="搜索传输记录"
            placeholder="搜索文件名或文字"
            autoComplete="off"
            onKeyDown={(e) => {
              if (e.key === 'Escape' && !e.nativeEvent.isComposing) {
                e.preventDefault();
                if (store.searchQuery) store.setSearchQuery('');
                else e.currentTarget.blur();
              }
            }}
          />
          {store.searchQuery ? (
            <button
              type="button"
              aria-label="清空搜索"
              onClick={() => {
                store.setSearchQuery('');
                input.current?.focus();
              }}
            >
              <X size={15} />
            </button>
          ) : (
            <kbd>/</kbd>
          )}
        </label>
      )}
      <button
        type="button"
        className="work-button task-button"
        aria-label="传输任务"
        title="传输任务"
        onClick={onTasks}
      >
        <ArrowDownUp size={16} />
        <span>传输任务</span>
        {count > 0 && <b>{count}</b>}
      </button>
    </header>
  );
}

export default observer(Header);
