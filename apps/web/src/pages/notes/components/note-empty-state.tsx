import { observer, useService } from '@rabjs/react';
import { useNavigate } from 'react-router-dom';
import { Plus } from 'lucide-react';
import { NoteService } from '../../../services/note.service';

function NoteEmptyState() {
  const noteService = useService(NoteService);
  const navigate = useNavigate();

  const handleCreate = async () => {
    await noteService.createNote();
    if (noteService.currentNoteId) {
      navigate(`/notes/${noteService.currentNoteId}`);
    }
  };

  return (
    <div className="flex flex-1 flex-col items-center justify-center px-6 text-center">
      <img
        alt=""
        src="/mascot-notes.webp"
        className="mb-5 h-36 w-44 object-contain md:h-44 md:w-52"
      />
      <p className="text-lg font-semibold text-[var(--text-primary)]">选择或新建一篇笔记</p>
      <p className="mt-1.5 text-xs text-[var(--text-secondary)]">
        随手记下的想法，会同步到你的其他设备
      </p>
      <button
        type="button"
        onClick={handleCreate}
        className="mt-5 inline-flex h-9 items-center gap-1.5 rounded-[10px] bg-[var(--primary)] px-4 text-xs font-medium text-[var(--on-primary)] transition-colors hover:bg-[var(--primary-hover)]"
      >
        <Plus size={15} />
        新建笔记
      </button>
    </div>
  );
}

export default observer(NoteEmptyState);
