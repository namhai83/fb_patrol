import { useState, type FormEvent } from 'react';
import { loginAdmin } from '../api';
import type { AuthSession } from '../types';

interface Props {
  onSuccess: (session: AuthSession) => void;
}

export function LoginView({ onSuccess }: Props) {
  const [username, setUsername] = useState('admin');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setLoading(true);
    try {
      const session = await loginAdmin(username, password);
      onSuccess(session);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Đăng nhập thất bại.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="login-shell">
      <form className="login-card" onSubmit={handleSubmit}>
        <h1>FiberPatrol Web Quản lý</h1>
        <p className="subtitle">
          Giám sát trực tuyến tuần tra cáp quang &amp; phân quyền người dùng
        </p>

        {error && <div className="error-banner">{error}</div>}

        <div className="field">
          <label htmlFor="username">Tên đăng nhập hoặc Email</label>
          <input
            id="username"
            type="text"
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            placeholder="admin"
            required
          />
        </div>

        <div className="field">
          <label htmlFor="password">Mật khẩu</label>
          <input
            id="password"
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Nhập mật khẩu"
            required
          />
        </div>

        <button
          type="submit"
          className="btn btn-primary"
          style={{ width: '100%', padding: '11px' }}
          disabled={loading}
        >
          {loading ? 'Đang đăng nhập...' : 'Đăng nhập hệ thống'}
        </button>
      </form>
    </div>
  );
}
