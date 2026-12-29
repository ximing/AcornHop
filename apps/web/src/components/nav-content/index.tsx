import { observer, useService } from '@rabjs/react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import {
  ArrowLeftRight,
  BookOpen,
  ChevronDown,
  FileText,
  Laptop,
  LogOut,
  Moon,
  PanelLeftClose,
  PanelLeftOpen,
  Plus,
  Search,
  Settings,
  Sun,
  X,
} from 'lucide-react';
import { AuthService } from '../../services/auth.service';
import { NoteService } from '../../services/note.service';
import { NoteSearchService } from '../../services/note-search.service';
import { useTheme } from '../../theme/theme-provider';
import { searchShortcutLabel } from '../note-search-dialog';
import BrandLogo from '../brand-logo';

interface NavContentProps {
  onNavigate?: () => void;
  onToggle?: () => void;
  compact?: boolean;
}

const links = [
  { path: '/', title: '文件传输', icon: ArrowLeftRight },
  { path: '/notes', title: '笔记', icon: BookOpen },
  { path: '/settings?tab=devices', title: '我的设备', icon: Laptop },
];

function NavContent({ onNavigate, onToggle, compact }: NavContentProps) {
  const auth = useService(AuthService);
  const notes = useService(NoteService);
  const search = useService(NoteSearchService);
  const location = useLocation();
  const navigate = useNavigate();
  const theme = useTheme();
  const dark = theme.resolvedTheme === 'dark';
  const user = auth.user;
  const name = user?.nickname || user?.email?.split('@')[0] || '用户';
  const inNotes = location.pathname.startsWith('/notes');
  const active = inNotes
    ? '/notes'
    : location.pathname === '/settings'
      ? new URLSearchParams(location.search).get('tab') === 'devices'
        ? '/settings?tab=devices'
        : '/settings'
      : '/';
  const recent = notes.notes.slice().sort((a, b) => b.updatedAt - a.updatedAt);
  const newNote = async () => {
    notes._saveNowFn?.();
    const id = await notes.createNote();
    if (id) {
      navigate('/notes/' + id);
      onNavigate?.();
    }
  };
  const themeLabel = dark ? '切换到浅色模式' : '切换到深色模式';
  const foldLabel = compact ? '展开侧栏' : '收起侧栏';

  return (
    <div className="work-nav">
      <div className="nav-brand">
        <Link to="/" onClick={onNavigate} aria-label="返回文件传输" title="搬栗鼠 AcornHop">
          <BrandLogo size={39} />
          {!compact && (
            <span>
              搬栗鼠<small lang="en">AcornHop</small>
            </span>
          )}
        </Link>
        {onToggle && (
          <button
            className="work-icon"
            type="button"
            onClick={onToggle}
            title={foldLabel}
            aria-label={foldLabel}
          >
            {compact ? <PanelLeftOpen size={18} /> : <PanelLeftClose size={18} />}
          </button>
        )}
        {onNavigate && (
          <button type="button" className="work-icon" aria-label="关闭菜单" onClick={onNavigate}>
            <X size={19} />
          </button>
        )}
      </div>
      <nav aria-label="主导航" className="nav-links">
        {links.map(({ path, title, icon: Icon }) => (
          <Link
            to={path}
            onClick={onNavigate}
            key={path}
            aria-current={active === path ? 'page' : undefined}
            className="work-link"
            title={title}
            aria-label={title}
          >
            <Icon size={19} />
            {!compact && title}
          </Link>
        ))}
      </nav>
      <div className="nav-note-tools">
        <button
          className="work-link"
          type="button"
          title="搜索笔记"
          aria-label="搜索笔记"
          onClick={() => {
            search.openPalette();
            onNavigate?.();
          }}
        >
          <Search size={17} />
          {!compact && (
            <>
              搜索笔记<kbd>{searchShortcutLabel()}</kbd>
            </>
          )}
        </button>
        <button
          className="work-icon"
          type="button"
          aria-label="新建笔记"
          title="新建笔记"
          onClick={newNote}
        >
          <Plus size={18} />
        </button>
      </div>
      {!compact && (
        <button
          className="note-section"
          type="button"
          aria-expanded={notes.noteListExpanded}
          onClick={() => notes.toggleNoteList()}
        >
          {inNotes ? '全部笔记' : '最近笔记'}
          <ChevronDown size={14} />
        </button>
      )}
      <div className="nav-notes">
        {!compact &&
          notes.noteListExpanded &&
          (recent.length ? (
            (inNotes ? recent : recent.slice(0, 6)).map((note) => (
              <Link
                key={note.id}
                to={'/notes/' + note.id}
                onClick={onNavigate}
                className="work-link"
                aria-current={location.pathname === '/notes/' + note.id ? 'page' : undefined}
                title={note.title}
              >
                <FileText size={15} />
                <span>{note.title || '未命名笔记'}</span>
              </Link>
            ))
          ) : (
            <button type="button" onClick={newNote} className="work-link first-note">
              写下第一篇笔记
            </button>
          ))}
      </div>
      <div className="nav-foot">
        <div className="nav-tools">
          <Link
            to="/settings"
            onClick={onNavigate}
            title="设置"
            aria-label="设置"
            className="work-link"
            aria-current={active === '/settings' ? 'page' : undefined}
          >
            <Settings size={18} />
            {!compact && '设置'}
          </Link>
          <button
            className="work-icon"
            title={themeLabel}
            aria-label={themeLabel}
            type="button"
            onClick={() => theme.setMode(dark ? 'light' : 'dark')}
          >
            {dark ? <Sun size={18} /> : <Moon size={18} />}
          </button>
        </div>
        <div className="nav-profile">
          <Link to="/settings" onClick={onNavigate} title={name}>
            {user?.avatarUrl ? (
              <img alt="" src={user.avatarUrl} />
            ) : (
              <b>{name.charAt(0).toUpperCase()}</b>
            )}
            {!compact && (
              <span>
                {name}
                <small>{user?.email}</small>
              </span>
            )}
          </Link>
          <button
            className="work-icon"
            title="退出登录"
            aria-label="退出登录"
            type="button"
            onClick={() => {
              // AppLayout clears the workspace and redirects after AuthService clears the user.
              void auth.logout().catch(() => console.warn('Remote sign-out failed'));
            }}
          >
            <LogOut size={17} />
          </button>
        </div>
      </div>
    </div>
  );
}

export default observer(NavContent);
