import { useEffect, useRef } from 'react';
import L from 'leaflet';
import type { ActivePatrol, PatrolLiveDetail } from '../types';

interface Props {
  activePatrols: ActivePatrol[];
  selectedDetail: PatrolLiveDetail | null;
  onSelectPatrol: (patrolId: string) => void;
}

const DEFAULT_CENTER: [number, number] = [21.0285, 105.8542]; // Hà Nội

export function LivePatrolMap({
  activePatrols,
  selectedDetail,
  onSelectPatrol,
}: Props) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const layerGroupRef = useRef<L.LayerGroup | null>(null);
  const fittedPatrolIdRef = useRef<string | null>(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;
    const map = L.map(containerRef.current).setView(DEFAULT_CENTER, 12);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
      maxZoom: 19,
    }).addTo(map);
    const group = L.layerGroup().addTo(map);
    mapRef.current = map;
    layerGroupRef.current = group;

    return () => {
      map.remove();
      mapRef.current = null;
      layerGroupRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const group = layerGroupRef.current;
    if (!map || !group) return;

    group.clearLayers();
    const boundsPoints: L.LatLngExpression[] = [];

    // 1. Vẽ marker vị trí mới nhất của tất cả tuyến đang tuần tra
    for (const patrol of activePatrols) {
      if (!patrol.latest_point) continue;
      const pos: L.LatLngExpression = [
        patrol.latest_point.latitude,
        patrol.latest_point.longitude,
      ];
      boundsPoints.push(pos);

      const isSelected = selectedDetail?.patrol.id === patrol.id;
      const color =
        patrol.status === 'in_progress' ? '#0f766e' : '#d97706';

      const marker = L.circleMarker(pos, {
        radius: isSelected ? 10 : 7,
        color: '#ffffff',
        weight: 2,
        fillColor: color,
        fillOpacity: 0.95,
      });
      marker.bindTooltip(
        `${patrol.route_code} — ${patrol.technician_name} (${
          patrol.status === 'in_progress' ? 'Đang đi' : 'Tạm dừng'
        })`,
        { direction: 'top' },
      );
      marker.on('click', () => onSelectPatrol(patrol.id));
      marker.addTo(group);
    }

    // 2. Vẽ chi tiết lộ trình polyline + điểm ảnh cho tuyến đang chọn
    if (selectedDetail) {
      const segments = new Map<number, L.LatLngExpression[]>();
      for (const pt of selectedDetail.points) {
        const list = segments.get(pt.segment_index) ?? [];
        const coord: L.LatLngExpression = [pt.latitude, pt.longitude];
        list.push(coord);
        segments.set(pt.segment_index, list);
        boundsPoints.push(coord);
      }

      const routeColor =
        selectedDetail.patrol.status === 'completed'
          ? '#475569'
          : selectedDetail.patrol.status === 'paused'
            ? '#d97706'
            : '#0f766e';

      for (const coords of segments.values()) {
        if (coords.length >= 2) {
          L.polyline(coords, {
            color: routeColor,
            weight: 4,
            opacity: 0.88,
          }).addTo(group);
        }
      }

      // Điểm bắt đầu
      if (selectedDetail.points.length > 0) {
        const first = selectedDetail.points[0];
        L.circleMarker([first.latitude, first.longitude], {
          radius: 6,
          color: '#ffffff',
          weight: 2,
          fillColor: '#2563eb',
          fillOpacity: 1,
        })
          .bindTooltip('Điểm xuất phát')
          .addTo(group);
      }

      // Marker ảnh hiện trường
      for (const ph of selectedDetail.photos) {
        L.circleMarker([ph.latitude, ph.longitude], {
          radius: 6,
          color: '#ffffff',
          weight: 2,
          fillColor: '#dc2626',
          fillOpacity: 0.95,
        })
          .bindTooltip(`Ảnh hiện trường (${ph.note || ph.file_name})`)
          .addTo(group);
      }

      if (
        boundsPoints.length > 0 &&
        fittedPatrolIdRef.current !== selectedDetail.patrol.id
      ) {
        fittedPatrolIdRef.current = selectedDetail.patrol.id;
        map.fitBounds(L.latLngBounds(boundsPoints), {
          padding: [40, 40],
          maxZoom: 16,
        });
      }
    } else if (boundsPoints.length > 0 && fittedPatrolIdRef.current !== '__all__') {
      fittedPatrolIdRef.current = '__all__';
      map.fitBounds(L.latLngBounds(boundsPoints), {
        padding: [40, 40],
        maxZoom: 15,
      });
    }
  }, [activePatrols, selectedDetail, onSelectPatrol]);

  return <div ref={containerRef} className="map-container" />;
}
