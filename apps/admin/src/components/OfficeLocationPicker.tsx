import { useEffect, useRef, useState } from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import { LocateFixed, Search } from 'lucide-react';

interface OfficeLocationPickerProps {
  latitude: number;
  longitude: number;
  radiusMeters: number;
  disabled?: boolean;
  onChange: (lat: number, lng: number) => void;
}

const PIN_ICON = L.divIcon({
  className: '',
  html: '<div style="width:20px;height:20px;border-radius:9999px;background:#4F46E5;border:3px solid #FFFFFF;box-shadow:0 2px 8px rgba(15,23,42,0.45);"></div>',
  iconSize: [20, 20],
  iconAnchor: [10, 10],
});

export function OfficeLocationPicker({
  latitude,
  longitude,
  radiusMeters,
  disabled = false,
  onChange,
}: OfficeLocationPickerProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markerRef = useRef<L.Marker | null>(null);
  const circleRef = useRef<L.Circle | null>(null);
  const onChangeRef = useRef(onChange);
  onChangeRef.current = onChange;

  const [query, setQuery] = useState('');
  const [searching, setSearching] = useState(false);
  const [statusMsg, setStatusMsg] = useState<string | null>(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current, {
      center: [latitude, longitude],
      zoom: 16,
    });

    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
      maxZoom: 19,
    }).addTo(map);

    const marker = L.marker([latitude, longitude], {
      icon: PIN_ICON,
      draggable: !disabled,
    }).addTo(map);

    const circle = L.circle([latitude, longitude], {
      radius: radiusMeters,
      color: '#4F46E5',
      fillColor: '#4F46E5',
      fillOpacity: 0.15,
      weight: 2,
    }).addTo(map);

    if (!disabled) {
      map.on('click', (e: L.LeafletMouseEvent) => {
        const nextLat = Number(e.latlng.lat.toFixed(6));
        const nextLng = Number(e.latlng.lng.toFixed(6));
        onChangeRef.current(nextLat, nextLng);
      });

      marker.on('dragend', () => {
        const pos = marker.getLatLng();
        const nextLat = Number(pos.lat.toFixed(6));
        const nextLng = Number(pos.lng.toFixed(6));
        onChangeRef.current(nextLat, nextLng);
      });
    }

    mapRef.current = map;
    markerRef.current = marker;
    circleRef.current = circle;

    return () => {
      map.remove();
      mapRef.current = null;
      markerRef.current = null;
      circleRef.current = null;
    };
  }, [disabled]);

  useEffect(() => {
    const map = mapRef.current;
    const marker = markerRef.current;
    const circle = circleRef.current;
    if (!map || !marker || !circle) return;

    const nextLatLng = L.latLng(latitude, longitude);
    marker.setLatLng(nextLatLng);
    circle.setLatLng(nextLatLng);
    circle.setRadius(radiusMeters);
    map.panTo(nextLatLng, { animate: true });
  }, [latitude, longitude, radiusMeters]);

  const handleSearch = async () => {
    const trimmed = query.trim();
    if (!trimmed) return;
    setSearching(true);
    setStatusMsg(null);
    try {
      const res = await fetch(
        `https://nominatim.openstreetmap.org/search?format=json&limit=1&q=${encodeURIComponent(trimmed)}`
      );
      if (!res.ok) throw new Error('Search failed.');
      const items = (await res.json()) as Array<{ lat: string; lon: string }>;
      if (!items.length) {
        setStatusMsg('Location not found. Try a more specific address.');
        return;
      }
      const nextLat = Number(Number(items[0].lat).toFixed(6));
      const nextLng = Number(Number(items[0].lon).toFixed(6));
      onChange(nextLat, nextLng);
      mapRef.current?.setView([nextLat, nextLng], 17);
    } catch {
      setStatusMsg('Failed to search location.');
    } finally {
      setSearching(false);
    }
  };

  const handleUseMyLocation = () => {
    if (!navigator.geolocation) {
      setStatusMsg('Geolocation is not supported by your browser.');
      return;
    }
    setStatusMsg(null);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const nextLat = Number(pos.coords.latitude.toFixed(6));
        const nextLng = Number(pos.coords.longitude.toFixed(6));
        onChange(nextLat, nextLng);
        mapRef.current?.setView([nextLat, nextLng], 17);
      },
      () => {
        setStatusMsg('Unable to get current location. Check browser permission.');
      },
      { enableHighAccuracy: true, timeout: 10000 }
    );
  };

  return (
    <div className="space-y-2.5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <label className="text-xs font-medium text-slate-600">
          Pick Office Location on Map (click map or drag pin)
        </label>
        <span className="text-xs text-slate-400">
          Blue circle = {radiusMeters}m geofence
        </span>
      </div>

      {!disabled && (
        <div className="flex flex-wrap gap-2">
          <div className="flex-1 min-w-52 flex gap-2">
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault();
                  void handleSearch();
                }
              }}
              placeholder="Search address or landmark..."
              className="flex-1 px-3 py-2 border border-slate-300 rounded-lg text-sm"
            />
            <button
              type="button"
              onClick={() => void handleSearch()}
              disabled={searching}
              className="inline-flex items-center gap-1.5 px-3 py-2 rounded-lg border border-slate-300 bg-white text-sm font-medium text-slate-700 hover:bg-slate-50 disabled:opacity-50"
            >
              <Search className="w-4 h-4" />
              {searching ? 'Searching...' : 'Search'}
            </button>
          </div>
          <button
            type="button"
            onClick={handleUseMyLocation}
            className="inline-flex items-center gap-1.5 px-3 py-2 rounded-lg border border-indigo-200 bg-indigo-50 text-sm font-medium text-indigo-700 hover:bg-indigo-100"
          >
            <LocateFixed className="w-4 h-4" />
            Use My Location
          </button>
        </div>
      )}

      {statusMsg && <p className="text-xs text-amber-700">{statusMsg}</p>}

      <div
        ref={containerRef}
        className="h-80 w-full rounded-xl border border-slate-200 z-0"
      />
    </div>
  );
}
