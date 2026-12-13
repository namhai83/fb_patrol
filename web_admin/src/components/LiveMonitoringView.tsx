import { useCallback, useEffect, useState } from 'react';
import {
  buildPhotoUrl,
  buildSseUrl,
  fetchActivePatrols,
  fetchHistoryPatrols,
  fetchPatrolLive,
} from '../api';
import type {
  ActivePatrol,
  CompletedPatrol,
  PatrolLiveDetail,
  PatrolPhoto,
} from '../types';
import { LivePatrolMap } from './LivePatrolMap';

interface Props {
  token: string;
  onSseStatusChange: (connected: boolean) => void;
  onAuthExpired: () => void;
}

function formatDuration(sec: number): string {
  const h = Math.floor(sec / 3600);
  const m = Math.floor((sec % 3600) / 60);
  const s = sec % 60;
  return h > 0 ? `${h}g ${m}p ${s}s` : `${m}p ${s}s`;
}

function formatDistance(meters: number): string {
  return meters >= 1000
    ? `${(meters / 1000).toFixed(2)} km`
    : `${Math.round(meters)} m`;
}

export function LiveMonitoringView({
  token,
  onSseStatusChange,
  onAuthExpired,
}: Props) {
  const [tab, setTab] = useState<'active' | 'history'>('active');
  const [activePatrols, setActivePatrols] = useState<ActivePatrol[]>([]);
  const [historyPatrols, setHistoryPatrols] = useState<CompletedPatrol[]>([]);
  const [selectedPatrolId, setSelectedPatrolId] = useState<string | null>(null);
  const [selectedDetail, setSelectedDetail] = useState<PatrolLiveDetail | null>(
    null,
  );
  const [previewPhoto, setPreviewPhoto] = useState<PatrolPhoto | null>(null);
  const [error, setError] = useState<string | null>(null);

  const loadLists = useCallback(async () => {
    try {
      const [active, history] = await Promise.all([
        fetchActivePatrols(token),
        fetchHistoryPatrols(token),
      ]);
      setActivePatrols(active);
      setHistoryPatrols(history);
      setError(null);
      setSelectedPatrolId((prev) => {
        if (prev) return prev;
        return active[0]?.id ?? history[0]?.id ?? null;
      });
    } catch (err) {
      const status = (err as { status?: number }).status;
      if (status === 401) {
        onAuthExpired();
        return;
      }
      setError(
        err instanceof Error ? err.message : 'Không thể tải danh sách tuần tra.',
      );
    }
  }, [token, onAuthExpired]);

  const loadDetail = useCallback(
    async (patrolId: string | null) => {
      if (!patrolId) {
        setSelectedDetail(null);
        return;
      }
      try {
        const detail = await fetchPatrolLive(token, patrolId);
        setSelectedDetail(detail);
      } catch {
        // Bỏ qua nếu phiên vừa bị xóa hoặc chưa sẵn sàng
      }
    },
    [token],
  );

  useEffect(() => {
    void loadLists();
    const timer = setInterval(() => {
      void loadLists();
    }, 10000);
    return () => clearInterval(timer);
  }, [loadLists]);

  useEffect(() => {
    void loadDetail(selectedPatrolId);
  }, [selectedPatrolId, loadDetail]);

  // Kết nối SSE real-time
  useEffect(() => {
    const es = new EventSource(buildSseUrl(token));
    es.addEventListener('connected', () => onSseStatusChange(true));
    es.addEventListener('patrol_upserted', () => {
      void loadLists();
      if (selectedPatrolId) void loadDetail(selectedPatrolId);
    });
    es.addEventListener('gps_batch', (ev) => {
      void loadLists();
      try {
        const data = JSON.parse((ev as MessageEvent).data) as {
          patrol_id?: string;
        };
        if (data.patrol_id && data.patrol_id === selectedPatrolId) {
          void loadDetail(selectedPatrolId);
        }
      } catch {
        // ignore
      }
    });
    es.addEventListener('photo_uploaded', (ev) => {
      void loadLists();
      try {
        const data = JSON.parse((ev as MessageEvent).data) as {
          patrol_id?: string;
        };
        if (data.patrol_id && data.patrol_id === selectedPatrolId) {
          void loadDetail(selectedPatrolId);
        }
      } catch {
        // ignore
      }
    });
    es.addEventListener('patrol_completed', () => {
      void loadLists();
      if (selectedPatrolId) void loadDetail(selectedPatrolId);
    });
    es.onerror = () => {
      onSseStatusChange(false);
    };

    return () => {
      onSseStatusChange(false);
      es.close();
    };
  }, [token, selectedPatrolId, loadLists, loadDetail, onSseStatusChange]);

  return (
    <div className="live-layout">
      <aside className="patrol-sidebar">
        <div className="sidebar-header">
          <button
            type="button"
            className={`btn btn-sm ${tab === 'active' ? 'btn-primary' : ''}`}
            style={{ flex: 1 }}
            onClick={() => setTab('active')}
          >
            Đang tuần tra ({activePatrols.length})
          </button>
          <button
            type="button"
            className={`btn btn-sm ${tab === 'history' ? 'btn-primary' : ''}`}
            style={{ flex: 1 }}
            onClick={() => setTab('history')}
          >
            Đã hoàn tất ({historyPatrols.length})
          </button>
        </div>

        {error && (
          <div style={{ padding: 10 }}>
            <div className="error-banner">{error}</div>
          </div>
        )}

        <div className="patrol-list">
          {tab === 'active' && activePatrols.length === 0 && (
            <p style={{ color: '#64748b', fontSize: 13, padding: 10 }}>
              Hiện chưa có tuyến cáp nào đang tuần tra trực tuyến.
            </p>
          )}

          {tab === 'active' &&
            activePatrols.map((p) => (
              <div
                key={p.id}
                className={`patrol-item ${
                  selectedPatrolId === p.id ? 'selected' : ''
                }`}
                onClick={() => setSelectedPatrolId(p.id)}
              >
                <div className="patrol-item-top">
                  <strong>{p.route_code}</strong>
                  <span
                    className={`badge ${
                      p.status === 'in_progress'
                        ? 'badge-active'
                        : 'badge-paused'
                    }`}
                  >
                    {p.status === 'in_progress' ? 'Đang tuần tra' : 'Tạm dừng'}
                  </span>
                </div>
                <div style={{ fontSize: 13, marginBottom: 4 }}>
                  {p.patrol_name}
                </div>
                <div style={{ fontSize: 12, color: '#64748b' }}>
                  KTV: {p.technician_name}
                </div>
                <div
                  style={{
                    fontSize: 12,
                    color: '#475569',
                    marginTop: 6,
                    display: 'flex',
                    justifyContent: 'space-between',
                  }}
                >
                  <span>{formatDistance(p.total_distance_m)}</span>
                  <span>
                    {p.gps_count} GPS · {p.photo_count} ảnh
                  </span>
                </div>
              </div>
            ))}

          {tab === 'history' && historyPatrols.length === 0 && (
            <p style={{ color: '#64748b', fontSize: 13, padding: 10 }}>
              Chưa có phiên tuần tra nào hoàn tất.
            </p>
          )}

          {tab === 'history' &&
            historyPatrols.map((p) => (
              <div
                key={p.id}
                className={`patrol-item ${
                  selectedPatrolId === p.id ? 'selected' : ''
                }`}
                onClick={() => setSelectedPatrolId(p.id)}
              >
                <div className="patrol-item-top">
                  <strong>{p.route_code}</strong>
                  <span className="badge badge-completed">
                    {p.server_report_code ?? 'Hoàn tất'}
                  </span>
                </div>
                <div style={{ fontSize: 13, marginBottom: 4 }}>
                  {p.patrol_name}
                </div>
                <div style={{ fontSize: 12, color: '#64748b' }}>
                  KTV: {p.technician_name}
                </div>
                <div
                  style={{
                    fontSize: 12,
                    color: '#475569',
                    marginTop: 6,
                    display: 'flex',
                    justifyContent: 'space-between',
                  }}
                >
                  <span>{formatDistance(p.total_distance_m)}</span>
                  <span>
                    {p.gps_point_count} GPS · {p.photo_count} ảnh
                  </span>
                </div>
              </div>
            ))}
        </div>
      </aside>

      <section className="map-stage">
        <LivePatrolMap
          activePatrols={activePatrols}
          selectedDetail={selectedDetail}
          onSelectPatrol={(id) => setSelectedPatrolId(id)}
        />

        {selectedDetail && (
          <div className="detail-drawer">
            <div
              style={{
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                flexWrap: 'wrap',
                gap: 8,
              }}
            >
              <div>
                <strong>
                  {selectedDetail.patrol.route_code} —{' '}
                  {selectedDetail.patrol.patrol_name}
                </strong>{' '}
                <span style={{ color: '#64748b', fontSize: 13 }}>
                  ({selectedDetail.patrol.technician_name} ·{' '}
                  {selectedDetail.patrol.technician_email})
                </span>
              </div>
              <div style={{ fontSize: 13, color: '#334155' }}>
                Quãng đường:{' '}
                <strong>
                  {formatDistance(selectedDetail.patrol.total_distance_m)}
                </strong>{' '}
                | Thời gian:{' '}
                <strong>
                  {formatDuration(selectedDetail.patrol.active_duration_sec)}
                </strong>{' '}
                | Điểm GPS: <strong>{selectedDetail.points.length}</strong> |
                Ảnh: <strong>{selectedDetail.photos.length}</strong>
              </div>
            </div>

            {selectedDetail.patrol.summary_note && (
              <div style={{ fontSize: 13, color: '#475569', marginTop: 6 }}>
                Ghi chú báo cáo: {selectedDetail.patrol.summary_note}
              </div>
            )}

            {selectedDetail.photos.length > 0 && (
              <div className="photo-strip">
                {selectedDetail.photos.map((ph) => (
                  <div
                    key={ph.id}
                    className="photo-thumb"
                    onClick={() => setPreviewPhoto(ph)}
                  >
                    <img
                      src={buildPhotoUrl(ph.image_url, token)}
                      alt={ph.file_name}
                    />
                    <div className="caption">
                      {ph.note ||
                        new Date(ph.captured_at).toLocaleTimeString('vi-VN')}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
      </section>

      {previewPhoto && (
        <div
          className="modal-backdrop"
          onClick={() => setPreviewPhoto(null)}
        >
          <div
            className="modal-box"
            style={{ maxWidth: 680 }}
            onClick={(e) => e.stopPropagation()}
          >
            <h3 style={{ marginTop: 0 }}>Ảnh hiện trường</h3>
            <img
              src={buildPhotoUrl(previewPhoto.image_url, token)}
              alt={previewPhoto.file_name}
              style={{ width: '100%', borderRadius: 8, marginBottom: 10 }}
            />
            <div style={{ fontSize: 13, color: '#334155' }}>
              <div>
                <strong>Tọa độ:</strong> {previewPhoto.latitude.toFixed(6)},{' '}
                {previewPhoto.longitude.toFixed(6)}
              </div>
              <div>
                <strong>Thời gian chụp:</strong>{' '}
                {new Date(previewPhoto.captured_at).toLocaleString('vi-VN')}
              </div>
              {previewPhoto.note && (
                <div>
                  <strong>Ghi chú:</strong> {previewPhoto.note}
                </div>
              )}
            </div>
            <div className="modal-actions">
              <button
                type="button"
                className="btn btn-primary"
                onClick={() => setPreviewPhoto(null)}
              >
                Đóng
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
