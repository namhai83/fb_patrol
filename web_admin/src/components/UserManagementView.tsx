import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { createUser, fetchUsers, updateUser } from '../api';
import type { UserRecord, UserRole } from '../types';

interface Props {
  token: string;
  currentUserRole: UserRole;
  onAuthExpired: () => void;
}

const ROLE_LABELS: Record<UserRole, string> = {
  admin: 'Quản trị viên',
  dispatcher: 'Điều hành',
  technician: 'Kỹ thuật viên (App)',
};

export function UserManagementView({
  token,
  currentUserRole,
  onAuthExpired,
}: Props) {
  const [users, setUsers] = useState<UserRecord[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [showCreate, setShowCreate] = useState(false);
  const [editingUser, setEditingUser] = useState<UserRecord | null>(null);

  // Create form state
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [role, setRole] = useState<UserRole>('technician');
  const [saving, setSaving] = useState(false);

  // Edit form state
  const [editFullName, setEditFullName] = useState('');
  const [editRole, setEditRole] = useState<UserRole>('technician');
  const [editPassword, setEditPassword] = useState('');

  const loadUsers = useCallback(async () => {
    try {
      const list = await fetchUsers(token);
      setUsers(list);
      setError(null);
    } catch (err) {
      const status = (err as { status?: number }).status;
      if (status === 401) {
        onAuthExpired();
        return;
      }
      setError(
        err instanceof Error ? err.message : 'Không tải được danh sách người dùng.',
      );
    }
  }, [token, onAuthExpired]);

  useEffect(() => {
    void loadUsers();
  }, [loadUsers]);

  async function handleCreateSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setSaving(true);
    try {
      await createUser(token, {
        username: username.trim(),
        password,
        full_name: fullName.trim() || username.trim(),
        email: email.trim() || undefined,
        role,
      });
      setShowCreate(false);
      setUsername('');
      setPassword('');
      setFullName('');
      setEmail('');
      setRole('technician');
      await loadUsers();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Không thể tạo tài khoản.');
    } finally {
      setSaving(false);
    }
  }

  function openEditModal(u: UserRecord) {
    setEditingUser(u);
    setEditFullName(u.full_name);
    setEditRole(u.role);
    setEditPassword('');
  }

  async function handleEditSubmit(e: FormEvent) {
    e.preventDefault();
    if (!editingUser) return;
    setError(null);
    setSaving(true);
    try {
      await updateUser(token, editingUser.id, {
        full_name: editFullName.trim(),
        role: editRole,
        ...(editPassword ? { password: editPassword } : {}),
      });
      setEditingUser(null);
      await loadUsers();
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Không thể cập nhật tài khoản.',
      );
    } finally {
      setSaving(false);
    }
  }

  async function handleToggleActive(u: UserRecord) {
    setError(null);
    try {
      await updateUser(token, u.id, { is_active: !u.is_active });
      await loadUsers();
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Không thể đổi trạng thái tài khoản.',
      );
    }
  }

  const isAdmin = currentUserRole === 'admin';

  return (
    <div className="page-container">
      <div className="card">
        <div className="card-header">
          <div>
            <h2 style={{ margin: 0, fontSize: 19 }}>
              Quản lý &amp; Cấp quyền Người dùng
            </h2>
            <p style={{ margin: '4px 0 0', fontSize: 13, color: '#64748b' }}>
              Cấp tài khoản (username, password) cho kỹ thuật viên đăng nhập App
              Android/iPhone và điều hành viên Web.
            </p>
          </div>
          {isAdmin && (
            <button
              type="button"
              className="btn btn-primary"
              onClick={() => setShowCreate(true)}
            >
              + Cấp tài khoản mới
            </button>
          )}
        </div>

        {error && <div className="error-banner">{error}</div>}

        <table>
          <thead>
            <tr>
              <th>Tên đăng nhập</th>
              <th>Họ và tên</th>
              <th>Email</th>
              <th>Vai trò</th>
              <th>Trạng thái</th>
              {isAdmin && <th>Thao tác</th>}
            </tr>
          </thead>
          <tbody>
            {users.map((u) => (
              <tr key={u.id}>
                <td>
                  <strong>{u.username}</strong>
                </td>
                <td>{u.full_name}</td>
                <td>{u.email}</td>
                <td>{ROLE_LABELS[u.role]}</td>
                <td>
                  <span
                    className={`badge ${
                      u.is_active ? 'badge-active' : 'badge-danger'
                    }`}
                  >
                    {u.is_active ? 'Đang hoạt động' : 'Đã khóa'}
                  </span>
                </td>
                {isAdmin && (
                  <td style={{ display: 'flex', gap: 6 }}>
                    <button
                      type="button"
                      className="btn btn-sm"
                      onClick={() => openEditModal(u)}
                    >
                      Sửa / Đổi MK
                    </button>
                    <button
                      type="button"
                      className={`btn btn-sm ${
                        u.is_active ? 'btn-danger' : 'btn-primary'
                      }`}
                      onClick={() => handleToggleActive(u)}
                    >
                      {u.is_active ? 'Khóa' : 'Mở khóa'}
                    </button>
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {showCreate && (
        <div
          className="modal-backdrop"
          onClick={() => setShowCreate(false)}
        >
          <form
            className="modal-box"
            onClick={(e) => e.stopPropagation()}
            onSubmit={handleCreateSubmit}
          >
            <h3 style={{ marginTop: 0 }}>Cấp tài khoản người dùng mới</h3>
            <div className="field">
              <label>Tên đăng nhập (username) *</label>
              <input
                type="text"
                value={username}
                onChange={(e) => setUsername(e.target.value)}
                placeholder="vd: kythuat02"
                required
              />
            </div>
            <div className="field">
              <label>Mật khẩu (tối thiểu 6 ký tự) *</label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                minLength={6}
                required
              />
            </div>
            <div className="field">
              <label>Họ và tên *</label>
              <input
                type="text"
                value={fullName}
                onChange={(e) => setFullName(e.target.value)}
                placeholder="Nguyễn Văn Bình"
                required
              />
            </div>
            <div className="field">
              <label>Email (tùy chọn)</label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="Để trống sẽ tự tạo @fiberpatrol.local"
              />
            </div>
            <div className="field">
              <label>Vai trò *</label>
              <select
                value={role}
                onChange={(e) => setRole(e.target.value as UserRole)}
              >
                <option value="technician">Kỹ thuật viên (App Mobile)</option>
                <option value="dispatcher">Điều hành (Chỉ xem Web)</option>
                <option value="admin">Quản trị viên (Toàn quyền)</option>
              </select>
            </div>
            <div className="modal-actions">
              <button
                type="button"
                className="btn"
                onClick={() => setShowCreate(false)}
              >
                Hủy
              </button>
              <button
                type="submit"
                className="btn btn-primary"
                disabled={saving}
              >
                {saving ? 'Đang lưu...' : 'Cấp tài khoản'}
              </button>
            </div>
          </form>
        </div>
      )}

      {editingUser && (
        <div
          className="modal-backdrop"
          onClick={() => setEditingUser(null)}
        >
          <form
            className="modal-box"
            onClick={(e) => e.stopPropagation()}
            onSubmit={handleEditSubmit}
          >
            <h3 style={{ marginTop: 0 }}>
              Cập nhật tài khoản: {editingUser.username}
            </h3>
            <div className="field">
              <label>Họ và tên</label>
              <input
                type="text"
                value={editFullName}
                onChange={(e) => setEditFullName(e.target.value)}
                required
              />
            </div>
            <div className="field">
              <label>Vai trò</label>
              <select
                value={editRole}
                onChange={(e) => setEditRole(e.target.value as UserRole)}
              >
                <option value="technician">Kỹ thuật viên (App Mobile)</option>
                <option value="dispatcher">Điều hành (Chỉ xem Web)</option>
                <option value="admin">Quản trị viên (Toàn quyền)</option>
              </select>
            </div>
            <div className="field">
              <label>Đặt lại mật khẩu mới (để trống nếu giữ nguyên)</label>
              <input
                type="password"
                value={editPassword}
                onChange={(e) => setEditPassword(e.target.value)}
                minLength={6}
              />
            </div>
            <div className="modal-actions">
              <button
                type="button"
                className="btn"
                onClick={() => setEditingUser(null)}
              >
                Hủy
              </button>
              <button
                type="submit"
                className="btn btn-primary"
                disabled={saving}
              >
                {saving ? 'Đang lưu...' : 'Lưu thay đổi'}
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
}
