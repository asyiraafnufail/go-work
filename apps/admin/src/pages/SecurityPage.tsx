import { useCallback, useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { QRCodeSVG } from 'qrcode.react';
import { RefreshCw } from 'lucide-react';
import { securityService } from '../services/securityService';
import { useAuth } from '../hooks/useAuth';
import type { QrChallengeData } from '../types/models';

export function SecurityPage() {
  const { profile } = useAuth();
  const queryClient = useQueryClient();
  const isAdmin = profile?.role === 'super_admin' || profile?.role === 'hr_admin';

  const [qr, setQr] = useState<QrChallengeData | null>(null);
  const [secondsLeft, setSecondsLeft] = useState(0);
  const [qrError, setQrError] = useState<string | null>(null);

  const loadQr = useCallback(async () => {
    try {
      const next = await securityService.generateQr();
      setQr(next);
      setSecondsLeft(next.expiry_seconds);
      setQrError(null);
    } catch (err) {
      setQrError(err instanceof Error ? err.message : 'Failed to generate QR.');
    }
  }, []);

  useEffect(() => {
    loadQr();
  }, [loadQr]);

  useEffect(() => {
    if (!qr) return;
    const timer = setInterval(() => {
      const diff = Math.max(0, Math.floor((new Date(qr.expires_at).getTime() - Date.now()) / 1000));
      setSecondsLeft(diff);
      if (diff === 0) {
        loadQr();
      }
    }, 1000);
    return () => clearInterval(timer);
  }, [qr, loadQr]);

  const { data: devices = [] } = useQuery({
    queryKey: ['device_registrations'],
    queryFn: securityService.listDevices,
    enabled: isAdmin,
  });

  const { data: events = [] } = useQuery({
    queryKey: ['security_events'],
    queryFn: securityService.listSecurityEvents,
    enabled: isAdmin,
  });

  const revokeMutation = useMutation({
    mutationFn: (id: string) => securityService.revokeDevice(id),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['device_registrations'] });
      queryClient.invalidateQueries({ queryKey: ['security_events'] });
    },
  });

  return (
    <div className="max-w-5xl space-y-6">
      <div>
        <h2 className="text-2xl font-semibold text-slate-900">Security &amp; Dynamic QR</h2>
        <p className="text-sm text-slate-600 mt-1">Office attendance QR kiosk, registered devices, and security events.</p>
      </div>

      <div className="bg-white border border-slate-200 rounded-xl p-6 flex flex-col sm:flex-row items-center gap-6">
        <div className="p-3 bg-white border border-slate-200 rounded-xl">
          {qr ? <QRCodeSVG value={qr.token} size={180} /> : <div className="w-[180px] h-[180px] bg-slate-100" />}
        </div>
        <div className="space-y-2">
          <h3 className="text-lg font-semibold text-slate-900">Office Dynamic QR</h3>
          <p className="text-sm text-slate-600">
            Auto-refreshes every {qr?.expiry_seconds ?? 45}s. Expires in{' '}
            <strong className="font-mono text-slate-900">{secondsLeft}s</strong>.
          </p>
          {qrError && <p className="text-xs text-red-600">{qrError}</p>}
          <button
            type="button"
            onClick={loadQr}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-slate-300 text-sm text-slate-700 hover:bg-slate-50"
          >
            <RefreshCw className="w-4 h-4" />
            Refresh Now
          </button>
        </div>
      </div>

      {isAdmin && (
        <>
          <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
            <div className="px-4 py-3 border-b border-slate-200 font-semibold text-sm text-slate-900">
              Registered Devices
            </div>
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-2.5 font-medium">Employee</th>
                  <th className="px-4 py-2.5 font-medium">Device</th>
                  <th className="px-4 py-2.5 font-medium">Platform</th>
                  <th className="px-4 py-2.5 font-medium">Status</th>
                  <th className="px-4 py-2.5 font-medium text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {devices.map((d) => (
                  <tr key={d.id}>
                    <td className="px-4 py-2.5 font-medium text-slate-900">{d.employee_name}</td>
                    <td className="px-4 py-2.5 text-slate-600">{d.device_name}</td>
                    <td className="px-4 py-2.5 text-slate-600">{d.platform}</td>
                    <td className="px-4 py-2.5">
                      <span className={`px-2 py-0.5 rounded-full text-xs ${d.revoked_at ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>
                        {d.revoked_at ? 'Revoked' : 'Active'}
                      </span>
                    </td>
                    <td className="px-4 py-2.5 text-right">
                      {!d.revoked_at && (
                        <button
                          type="button"
                          onClick={() => revokeMutation.mutate(d.id)}
                          className="text-xs font-medium text-red-700 underline"
                        >
                          Revoke
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="bg-white border border-slate-200 rounded-xl overflow-x-auto">
            <div className="px-4 py-3 border-b border-slate-200 font-semibold text-sm text-slate-900">
              Recent Security Events
            </div>
            <table className="w-full text-left text-sm">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600">
                <tr>
                  <th className="px-4 py-2.5 font-medium">Time</th>
                  <th className="px-4 py-2.5 font-medium">Employee</th>
                  <th className="px-4 py-2.5 font-medium">Event</th>
                  <th className="px-4 py-2.5 font-medium">Severity</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-200">
                {events.map((ev) => (
                  <tr key={ev.id}>
                    <td className="px-4 py-2.5 font-mono text-xs">{new Date(ev.created_at).toLocaleString()}</td>
                    <td className="px-4 py-2.5 text-slate-900">{ev.employee_name}</td>
                    <td className="px-4 py-2.5 text-slate-600">{ev.event_type}</td>
                    <td className="px-4 py-2.5">
                      <span className={`px-2 py-0.5 rounded-full text-xs ${ev.severity === 'high' ? 'bg-red-50 text-red-700' : ev.severity === 'medium' ? 'bg-amber-50 text-amber-700' : 'bg-slate-100 text-slate-700'}`}>
                        {ev.severity}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      )}
    </div>
  );
}
