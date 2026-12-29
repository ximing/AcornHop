import { useState, useEffect } from 'react';
import { Outlet, useLocation, Navigate } from 'react-router-dom';
import { observer, useService } from '@rabjs/react';
import './workspace.css';
import './secondary.css';
import { useIsWide } from '../../hooks/use-is-wide';
import { AuthService } from '../../services/auth.service';
import { NoteService } from '../../services/note.service';
import { HomeService } from '../../pages/home/home.service';
import { SocketService } from '../../services/socket.service';
import { DeviceService } from '../../services/device.service';
import type { Device, TransferSession } from '@zen-send/shared';
import Sidebar from '../sidebar';
import Drawer from '../drawer';
import Header from '../header';
import TaskPanel from '../task-panel';
import Toast from '../toast';
import NoteSearchDialog from '../note-search-dialog';

function AppLayoutInner() {
  const isWide = useIsWide();
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [tasksOpen, setTasksOpen] = useState(false);
  const location = useLocation();
  const isHome = location.pathname === '/' || location.pathname === '/search';
  const authService = useService(AuthService);
  const devices = useService(DeviceService);
  const noteService = useService(NoteService);
  const homeService = useService(HomeService);
  const socketService = useService(SocketService);

  // Connect socket and initialize services when authenticated
  useEffect(() => {
    if (authService.isAuthenticated) {
      socketService.connect();
      noteService.loadNoteList();
    } else {
      socketService.disconnect();
      homeService.resetWorkspace();
      devices.updateDevices([]);
      noteService.notes = [];
      noteService.currentNote = null;
      noteService.currentNoteId = '';
    }
  }, [authService.isAuthenticated, socketService, homeService, noteService, devices]);

  useEffect(() => {
    if (!authService.isAuthenticated) return;
    const update = (items: Device[]) => devices.updateDevices(items);
    socketService.onDeviceList(update);
    void devices.loadDevices();
    return () => socketService.offDeviceList(update);
  }, [authService.isAuthenticated, devices, socketService]);

  // Keep the transfer list current while the file page is unmounted, including
  // when the user is reading notes.
  useEffect(() => {
    if (!authService.isAuthenticated) return;

    const handleTransferNew = (data: unknown) => {
      const session = (data as { session?: TransferSession } | null)?.session;
      if (session) homeService.addTransfer(session);
    };
    const handleTransferComplete = (data: unknown) => {
      const sessionId = (data as { sessionId?: string } | null)?.sessionId;
      if (sessionId) homeService.markTransferComplete(sessionId);
    };
    const refresh = () => {
      void homeService.refreshTransfers();
    };
    const handleVisibilityChange = () => {
      if (document.visibilityState === 'visible') refresh();
    };

    socketService.onTransferNew(handleTransferNew);
    socketService.onTransferComplete(handleTransferComplete);
    socketService.onConnect(refresh);
    document.addEventListener('visibilitychange', handleVisibilityChange);
    if (socketService.isConnected) refresh();

    return () => {
      socketService.offTransferNew(handleTransferNew);
      socketService.offTransferComplete(handleTransferComplete);
      socketService.offConnect(refresh);
      document.removeEventListener('visibilitychange', handleVisibilityChange);
    };
  }, [authService.isAuthenticated, homeService, socketService]);

  useEffect(() => {
    setDrawerOpen(false);
    setTasksOpen(false);
  }, [location.pathname, isWide]);

  if (!authService.isAuthenticated) return <Navigate to="/login" replace />;

  return (
    <div className="workspace">
      {isWide && <Sidebar />}
      <div className="work-area">
        {(isHome || (!isWide && !location.pathname.startsWith('/notes/'))) && (
          <Header
            home={isHome}
            onMenuPress={isWide ? undefined : () => setDrawerOpen(true)}
            onTasks={() => setTasksOpen(true)}
          />
        )}
        <Outlet />
      </div>
      {!isWide && drawerOpen && <Drawer onClose={() => setDrawerOpen(false)} />}
      {tasksOpen && <TaskPanel onClose={() => setTasksOpen(false)} />}
      <NoteSearchDialog />
      <Toast />
    </div>
  );
}

export default observer(AppLayoutInner);
