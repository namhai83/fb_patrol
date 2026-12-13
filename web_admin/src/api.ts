import type {
  ActivePatrol,
  AuthSession,
  CompletedPatrol,
  PatrolLiveDetail,
  UserRecord,
  UserRole,
} from './types';

const API_BASE =
  (import.meta.env.VITE_API_BASE_URL as string | undefined)?.replace(/\/+$/, '') ||
  '/api/v1';

const STORAGE_KEY = 'fiberpatrol_admin_session';

export function loadStoredSession(): AuthSession | null {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as AuthSession;
  } catch {
    return null;
  }
}

export function saveStoredSession(session: AuthSession | null): void {
  if (!session) {
    localStorage.removeItem(STORAGE_KEY);
    return;
  }
  localStorage.setItem(STORAGE_KEY, JSON.stringify(session));
}

async function requestJson<T>(
  path: string,
  options: RequestInit = {},
  token?: string,
): Promise<T> {
  const headers = new Headers(options.headers);
  if (options.body && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json');
  }
  if (token) {
    headers.set('Authorization', `Bearer ${token}`);
  }

  const res = await fetch(`${API_BASE}${path}`, {
    ...options,
    headers,
  });

  const data = (await res.json().catch(() => ({}))) as Record<string, unknown>;
  if (!res.ok) {
    const errObj = data.error as Record<string, unknown> | undefined;
    const msg =
      (typeof errObj?.message === 'string' && errObj.message) ||
      `Lỗi máy chủ (${res.status})`;
    const err = new Error(msg) as Error & { status?: number };
    err.status = res.status;
    throw err;
  }
  return data as T;
}

export async function loginAdmin(
  identifier: string,
  password: string,
): Promise<AuthSession> {
  const res = await requestJson<{
    access_token: string;
    refresh_token: string;
    technician: {
      technician_id: string;
      technician_email: string;
      technician_name: string;
      username?: string;
      role?: UserRole;
    };
  }>('/auth/login', {
    method: 'POST',
    body: JSON.stringify({
      username: identifier.trim(),
      password,
    }),
  });

  const role = res.technician.role ?? 'technician';
  if (role !== 'admin' && role !== 'dispatcher') {
    throw new Error(
      'Tài khoản này là Kỹ thuật viên, không có quyền truy cập Web Quản lý.',
    );
  }

  const session: AuthSession = {
    accessToken: res.access_token,
    refreshToken: res.refresh_token,
    user: {
      id: res.technician.technician_id,
      username: res.technician.username ?? identifier.trim(),
      email: res.technician.technician_email,
      fullName: res.technician.technician_name,
      role,
    },
  };
  saveStoredSession(session);
  return session;
}

export async function fetchActivePatrols(token: string): Promise<ActivePatrol[]> {
  const res = await requestJson<{ patrols: ActivePatrol[] }>(
    '/admin/patrols/active',
    {},
    token,
  );
  return res.patrols;
}

export async function fetchHistoryPatrols(
  token: string,
): Promise<CompletedPatrol[]> {
  const res = await requestJson<{ patrols: CompletedPatrol[] }>(
    '/admin/patrols/history',
    {},
    token,
  );
  return res.patrols;
}

export async function fetchPatrolLive(
  token: string,
  patrolId: string,
): Promise<PatrolLiveDetail> {
  return requestJson<PatrolLiveDetail>(
    `/admin/patrols/${encodeURIComponent(patrolId)}/live`,
    {},
    token,
  );
}

export async function fetchUsers(token: string): Promise<UserRecord[]> {
  const res = await requestJson<{ users: UserRecord[] }>(
    '/admin/users',
    {},
    token,
  );
  return res.users;
}

export async function createUser(
  token: string,
  payload: {
    username: string;
    password: string;
    full_name: string;
    email?: string;
    role: UserRole;
  },
): Promise<UserRecord> {
  const res = await requestJson<{ user: UserRecord }>(
    '/admin/users',
    {
      method: 'POST',
      body: JSON.stringify(payload),
    },
    token,
  );
  return res.user;
}

export async function updateUser(
  token: string,
  userId: string,
  payload: {
    full_name?: string;
    email?: string;
    role?: UserRole;
    is_active?: boolean;
    password?: string;
  },
): Promise<UserRecord> {
  const res = await requestJson<{ user: UserRecord }>(
    `/admin/users/${encodeURIComponent(userId)}`,
    {
      method: 'PATCH',
      body: JSON.stringify(payload),
    },
    token,
  );
  return res.user;
}

export function buildPhotoUrl(imageUrlPath: string, token: string): string {
  const cleanPath = imageUrlPath.replace(/^\/api\/v1/, '');
  return `${API_BASE}${cleanPath}?token=${encodeURIComponent(token)}`;
}

export function buildSseUrl(token: string): string {
  return `${API_BASE}/admin/stream?token=${encodeURIComponent(token)}`;
}
