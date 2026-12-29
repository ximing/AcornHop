import { Navigate } from 'react-router-dom';

// Preserve old device bookmarks and replace the history entry with the settings tab.
export default function DevicesPage() {
  return <Navigate to="/settings?tab=devices" replace />;
}
