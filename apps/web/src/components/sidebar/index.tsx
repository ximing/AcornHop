import { useState } from 'react';
import NavContent from '../nav-content';

const preference = 'zen-send-sidebar-collapsed';

export default function Sidebar() {
  const [compact, setCompact] = useState(() => localStorage.getItem(preference) === 'true');
  return (
    <aside className={compact ? 'work-sidebar compact' : 'work-sidebar'}>
      <NavContent
        compact={compact}
        onToggle={() => {
          localStorage.setItem(preference, String(!compact));
          setCompact(!compact);
        }}
      />
    </aside>
  );
}
