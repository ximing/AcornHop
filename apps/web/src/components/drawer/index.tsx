import ModalFrame from '../modal-frame';
import NavContent from '../nav-content';

export default function Drawer({ onClose }: { onClose: () => void }) {
  return (
    <ModalFrame label="导航菜单" className="navigation" onClose={onClose}>
      <div>
        <NavContent onNavigate={onClose} />
      </div>
    </ModalFrame>
  );
}
