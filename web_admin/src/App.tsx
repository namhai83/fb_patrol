import { useCallback, useState } from 'react';
import { loadStoredSession, saveStoredSession } from './api';
import { LiveMonitoringView } from './components/LiveMonitoringView';
import { LoginView } from './components/LoginView';
import { UserManagementView } from './components/UserManagementView';
import type { AuthSession } from './types';

export function App() {
  const [session, setSession] = useState<AuthSession | null>(() =>
    loadStoredSession(),
  );
  const [page, setPage] = useState<'live' | 'users'>('live');
  const [sseConnected, setSseConnected] = useState(false);

  const handleLogout = useCallback(() => {
    saveStoredSession(null);
    setSession(null);
    setSseConnected(false);
  }, []);

  if (!session) {
    return <LoginView onSuccess={(s) => setSession(s)} />;
  }

  return (
    <div className="app-shell">
      <header className="topbar">
        <div className="topbar-left">
          <span className="brand">FiberPatrol Quản lý</span>
          <nav className="nav-tabs">
            <button
              type="button"
              className={`nav-btn ${page === 'live' ? 'active' : ''}`}
              onClick={() => setPage('live')}
            >
              Giám sát trực tuyến
            </button>
            <button
              type="button"
              className={`nav-btn ${page === 'users' ? 'active' : ''}`}
              onClick={() => setPage('users')}
            >
              Cấp quyền người dùng
            </button>
          </nav>
        </div>
        <div className="topbar-right">
          {page === 'live' && (
            <span
              className={`sse-pill ${sseConnected ? 'online' : 'offline'}`}
            >
              {sseConnected ? '● Trực tuyến (SSE)' : '○ Đang đồng bộ'}
            </span>
          )}
          <span>
            {session.user.fullName} ({session.user.role})
          </span>
          <button
            type="button"
            className="btn btn-sm"
            onClick={handleLogout}
          >
            Đăng xuất
          </button>
        </div>
      </header>

      {page === 'live' ? (
        <LiveMonitoringView
          token={session.accessToken}
          onSseStatusChange={setSseConnected}
          onAuthExpired={handleLogout}
        />
      ) : (
        <UserManagementView
          token={session.accessToken}
          currentUserRole={session.user.role}
          onAuthExpired={handleLogout}
        />
      )}
    </div>
  );
}
