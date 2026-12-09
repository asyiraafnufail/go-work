import { useEffect, useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Trash2 } from 'lucide-react';
import { companyService } from '../services/companyService';
import { useAuth } from '../hooks/useAuth';
import { OfficeLocationPicker } from '../components/OfficeLocationPicker';

export function SettingsPage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const { data: company, isLoading } = useQuery({
    queryKey: ['company'],
    queryFn: companyService.getMyCompany,
  });

  const { data: holidays = [] } = useQuery({
    queryKey: ['holidays'],
    queryFn: companyService.listHolidays,
  });

  const [name, setName] = useState('');
  const [timezone, setTimezone] = useState('Asia/Jakarta');
  const [lat, setLat] = useState('');
  const [lng, setLng] = useState('');
  const [radius, setRadius] = useState('100');
  const [maxAccuracy, setMaxAccuracy] = useState('50');
  const [requireQr, setRequireQr] = useState(false);
  const [qrExpiry, setQrExpiry] = useState('45');
  const [holidayDate, setHolidayDate] = useState('');
  const [holidayName, setHolidayName] = useState('');
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (company) {
      setName(company.name);
      setTimezone(company.timezone);
      setLat(String(company.office_latitude));
      setLng(String(company.office_longitude));
      setRadius(String(company.office_radius_meters));
      setMaxAccuracy(String(company.max_gps_accuracy_meters));
      setRequireQr(company.require_qr_attendance);
      setQrExpiry(String(company.qr_expiry_seconds));
    }
  }, [company]);

  const updateMutation = useMutation({
    mutationFn: () =>
      companyService.updateCompany(company!.id, {
        name: name.trim(),
        timezone: timezone.trim(),
        office_latitude: Number(lat),
        office_longitude: Number(lng),
        office_radius_meters: Number(radius),
        max_gps_accuracy_meters: Number(maxAccuracy),
        require_qr_attendance: requireQr,
        qr_expiry_seconds: Number(qrExpiry),
      }),
    onSuccess: () => {
      setError(null);
      setMessage('Office settings saved.');
      queryClient.invalidateQueries({ queryKey: ['company'] });
    },
    onError: (err) => {
      setMessage(null);
      setError(err instanceof Error ? err.message : 'Failed to save settings.');
    },
  });

  const addHolidayMutation = useMutation({
    mutationFn: () => companyService.createHoliday(company!.id, holidayDate, holidayName),
    onSuccess: () => {
      setHolidayDate('');
      setHolidayName('');
      setError(null);
      queryClient.invalidateQueries({ queryKey: ['holidays'] });
    },
    onError: (err) => setError(err instanceof Error ? err.message : 'Failed to add holiday.'),
  });

  const deleteHolidayMutation = useMutation({
    mutationFn: (id: string) => companyService.deleteHoliday(id),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['holidays'] }),
  });

  const handleSave = (e: FormEvent) => {
    e.preventDefault();
    if (!company) return;
    updateMutation.mutate();
  };

  if (isLoading) return <p className="text-sm text-slate-500">Loading settings...</p>;

  return (
    <div className="max-w-3xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Office &amp; Company Settings</h2>
        <p className="text-sm text-slate-600 mt-1">Configure geofence coordinates, GPS accuracy, and holidays.</p>
      </div>

      {message && (
        <div className="p-3 rounded-lg bg-emerald-50 border border-emerald-200 text-sm text-emerald-700">{message}</div>
      )}
      {error && (
        <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-sm text-red-700">{error}</div>
      )}

      <form onSubmit={handleSave} className="bg-white border border-slate-200 rounded-xl p-5 grid grid-cols-1 md:grid-cols-2 gap-4">
        <div>
          <label className="block text-xs text-slate-500 mb-1">Company Name</label>
          <input type="text" required disabled={!isAdmin} value={name} onChange={(e) => setName(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">Timezone</label>
          <input type="text" required disabled={!isAdmin} value={timezone} onChange={(e) => setTimezone(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">Office Latitude</label>
          <input type="number" step="any" required disabled={!isAdmin} value={lat} onChange={(e) => setLat(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">Office Longitude</label>
          <input type="number" step="any" required disabled={!isAdmin} value={lng} onChange={(e) => setLng(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">Geofence Radius (meters)</label>
          <input type="number" min={10} max={5000} required disabled={!isAdmin} value={radius} onChange={(e) => setRadius(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div className="md:col-span-2">
          <OfficeLocationPicker
            latitude={Number.isFinite(Number(lat)) && lat !== '' ? Number(lat) : -6.2}
            longitude={Number.isFinite(Number(lng)) && lng !== '' ? Number(lng) : 106.816666}
            radiusMeters={Number.isFinite(Number(radius)) && Number(radius) >= 10 ? Number(radius) : 100}
            disabled={!isAdmin}
            onChange={(nextLat, nextLng) => {
              setLat(String(nextLat));
              setLng(String(nextLng));
            }}
          />
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">Max GPS Accuracy (meters)</label>
          <input type="number" min={5} max={500} required disabled={!isAdmin} value={maxAccuracy} onChange={(e) => setMaxAccuracy(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        <div className="flex items-center gap-2 pt-4">
          <input id="requireQr" type="checkbox" disabled={!isAdmin} checked={requireQr} onChange={(e) => setRequireQr(e.target.checked)} />
          <label htmlFor="requireQr" className="text-sm text-slate-700">Require Dynamic QR for Attendance</label>
        </div>
        <div>
          <label className="block text-xs text-slate-500 mb-1">QR Expiry (seconds, 15–120)</label>
          <input type="number" min={15} max={120} required disabled={!isAdmin} value={qrExpiry} onChange={(e) => setQrExpiry(e.target.value)} className="w-full px-3 py-2 border border-slate-300 rounded-lg text-sm" />
        </div>
        {isAdmin && (
          <div className="md:col-span-2 flex justify-end">
            <button type="submit" disabled={updateMutation.isPending} className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium disabled:opacity-50">
              {updateMutation.isPending ? 'Saving...' : 'Save Settings'}
            </button>
          </div>
        )}
      </form>

      <div className="bg-white border border-slate-200 rounded-xl p-5 space-y-4">
        <h3 className="font-semibold text-slate-900">Company Holidays</h3>
        {isAdmin && (
          <form
            onSubmit={(e) => {
              e.preventDefault();
              if (company && holidayDate && holidayName.trim()) addHolidayMutation.mutate();
            }}
            className="flex flex-wrap gap-2"
          >
            <input type="date" required value={holidayDate} onChange={(e) => setHolidayDate(e.target.value)} className="px-3 py-2 border border-slate-300 rounded-lg text-sm" />
            <input type="text" required placeholder="Holiday name" value={holidayName} onChange={(e) => setHolidayName(e.target.value)} className="flex-1 min-w-44 px-3 py-2 border border-slate-300 rounded-lg text-sm" />
            <button type="submit" disabled={addHolidayMutation.isPending} className="px-4 py-2 rounded-lg bg-slate-900 text-white text-sm font-medium">
              Add Holiday
            </button>
          </form>
        )}
        <ul className="divide-y divide-slate-200 text-sm">
          {holidays.length === 0 ? (
            <li className="py-2 text-slate-500">No holidays configured.</li>
          ) : (
            holidays.map((h) => (
              <li key={h.id} className="py-2.5 flex items-center justify-between">
                <span>
                  <strong className="font-mono text-xs mr-2">{h.holiday_date}</strong>
                  {h.name}
                </span>
                {isAdmin && (
                  <button type="button" onClick={() => deleteHolidayMutation.mutate(h.id)} className="text-slate-400 hover:text-red-600">
                    <Trash2 className="w-4 h-4" />
                  </button>
                )}
              </li>
            ))
          )}
        </ul>
      </div>
    </div>
  );
}
