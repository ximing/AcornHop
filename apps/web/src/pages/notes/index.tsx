import { useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { observer, useService } from '@rabjs/react';
import { FileText, Plus, Search, Trash2 } from 'lucide-react';
import { NoteService } from '../../services/note.service';
import { NoteSearchService } from '../../services/note-search.service';
import { ToastService } from '../../components/toast/toast.service';
import { searchShortcutLabel } from '../../components/note-search-dialog';
import { transferTime } from '../home/transfer-view';
import NoteEditor from './components/note-editor';
import NoteEmptyState from './components/note-empty-state';

function NotesPage() {
  const { id } = useParams<{ id: string }>();
  const notes = useService(NoteService);
  const search = useService(NoteSearchService);
  const toast = useService(ToastService);
  const navigate = useNavigate();
  const [creating, setCreating] = useState(false);

  useEffect(() => {
    if (id && id !== notes.currentNoteId) {
      notes._saveNowFn?.();
      void notes.loadNote(id);
    }
  }, [id, notes]);

  const create = async () => {
    setCreating(true);
    try {
      const next = await notes.createNote();
      if (next) navigate('/notes/' + next);
    } finally {
      setCreating(false);
    }
  };

  if (id) return <NoteEditor />;

  return (
    <main className="secondary-page">
      <header className="page-title">
        <h1>笔记</h1>
        <button
          type="button"
          className="work-button note-search-trigger"
          aria-label="搜索全部笔记"
          onClick={() => search.openPalette()}
        >
          <Search size={17} />
          <span>搜索标题或正文</span>
          <kbd>{searchShortcutLabel()}</kbd>
        </button>
        <button type="button" className="work-button primary" disabled={creating} onClick={create}>
          <Plus size={17} />
          新建笔记
        </button>
      </header>
      {notes.notes.length === 0 ? (
        <NoteEmptyState />
      ) : (
        <section className="note-library" aria-label="全部笔记">
          <div className="note-line note-labels">
            <span>标题</span>
            <span>最近修改</span>
            <span>操作</span>
          </div>
          <div className="note-rows">
            {notes.notes
              .slice()
              .sort((a, b) => b.updatedAt - a.updatedAt)
              .map((note) => (
                <div key={note.id} className="note-line">
                  <Link to={'/notes/' + note.id}>
                    <FileText size={18} />
                    <span>{note.title || '未命名笔记'}</span>
                  </Link>
                  <time>{transferTime(note.updatedAt)}</time>
                  <button
                    type="button"
                    className="work-icon"
                    aria-label={'删除笔记 ' + note.title}
                    title="删除笔记"
                    onClick={async () => {
                      if (
                        await toast.confirm('确定删除笔记“' + (note.title || '未命名笔记') + '”？')
                      )
                        await notes.deleteNote(note.id);
                    }}
                  >
                    <Trash2 size={16} />
                  </button>
                </div>
              ))}
          </div>
        </section>
      )}
    </main>
  );
}

export default observer(NotesPage);
