export type UserRole = 'admin' | 'dispatcher' | 'technician';

export interface AuthSession {
  accessToken: string;
  refreshToken: string;
  user: {
    id: string;
    username: string;
    email: string;
    fullName: string;
    role: UserRole;
  };
}

export interface UserRecord {
  id: string;
  username: string;
  email: string;
  full_name: string;
  role: UserRole;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface ActivePatrol {
  id: string;
  technician_id: string;
  technician_email: string;
  technician_name: string;
  route_code: string;
  patrol_name: string;
  status: 'in_progress' | 'paused';
  started_at: string;
  updated_at: string;
  active_duration_sec: number;
  total_distance_m: number;
  reference_route_name: string | null;
  gps_count: number;
  photo_count: number;
  latest_point: {
    latitude: number;
    longitude: number;
    recorded_at: string | null;
  } | null;
}

export interface CompletedPatrol {
  id: string;
  technician_name: string;
  technician_email: string;
  route_code: string;
  patrol_name: string;
  status: 'completed';
  started_at: string;
  ended_at: string | null;
  submitted_at: string | null;
  active_duration_sec: number;
  total_distance_m: number;
  server_report_code: string | null;
  gps_point_count: number;
  photo_count: number;
  summary_note: string | null;
}

export interface GpsPoint {
  id: string;
  sequence_no: number;
  segment_index: number;
  latitude: number;
  longitude: number;
  altitude: number | null;
  accuracy: number;
  speed: number;
  recorded_at: string;
}

export interface PatrolPhoto {
  id: string;
  file_name: string;
  latitude: number;
  longitude: number;
  captured_at: string;
  watermark_text: string;
  note: string | null;
  image_url: string;
}

export interface PatrolLiveDetail {
  patrol: {
    id: string;
    technician_name: string;
    technician_email: string;
    route_code: string;
    patrol_name: string;
    status: 'in_progress' | 'paused' | 'completed';
    started_at: string;
    active_duration_sec: number;
    total_distance_m: number;
    summary_note: string | null;
  };
  points: GpsPoint[];
  photos: PatrolPhoto[];
}
