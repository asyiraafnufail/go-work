-- Phase 5 Hardening: Tighten profiles grants, fix QR validation order in check_in/check_out, and add 90-day selfie cleanup RPC

revoke insert, delete on public.profiles from authenticated;

create or replace function public.check_in(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null,
  p_installation_id uuid default null,
  p_qr_token text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_now timestamptz := now();
  v_emp public.profiles%rowtype;
  v_company public.companies%rowtype;
  v_shift public.scheduled_shifts%rowtype;
  v_tpl public.shift_templates%rowtype;
  v_existing_event public.attendance_events%rowtype;
  v_device_id uuid;
  v_qr_res jsonb;
  v_method text := 'gps';
  v_session_id uuid;
  v_distance double precision;
  v_late_minutes integer := 0;
  v_risk_flags jsonb := '[]'::jsonb;
  v_needs_review boolean := false;
  v_status public.attendance_status;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_idempotency_key is not null then
    select * into v_existing_event from public.attendance_events where idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('success', true, 'data', jsonb_build_object('session_id', v_existing_event.attendance_session_id, 'idempotent', true), 'error', null);
    end if;
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee profile not found.'));
  end if;

  select * into v_company from public.companies where id = v_emp.company_id;

  if p_installation_id is not null then
    select id into v_device_id from public.device_registrations
    where employee_id = v_uid and installation_id = p_installation_id and revoked_at is null
    limit 1;
    if v_device_id is null then
      insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
      values (v_emp.company_id, v_uid, 'device_not_authorized', 'high', jsonb_build_object('installation_id', p_installation_id));
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DEVICE_NOT_AUTHORIZED', 'message', 'This device is not registered or has been revoked.'));
    end if;
    update public.device_registrations set last_seen_at = v_now where id = v_device_id;
  end if;

  if v_company.require_qr_attendance and coalesce(trim(p_qr_token), '') = '' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_REQUIRED', 'message', 'Dynamic QR scan is required for attendance.'));
  end if;

  select * into v_shift from public.scheduled_shifts where id = p_scheduled_shift_id and employee_id = v_uid and status <> 'cancelled';
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'SHIFT_NOT_FOUND', 'message', 'Scheduled shift not found.'));
  end if;

  select * into v_tpl from public.shift_templates where id = v_shift.shift_template_id;

  if v_now < (v_shift.starts_at - make_interval(mins => v_tpl.early_checkin_minutes)) or v_now > v_shift.ends_at then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_SHIFT_WINDOW', 'message', 'Check-in is outside the allowed shift time window.'));
  end if;

  if p_latitude < -90 or p_latitude > 90 or p_longitude < -180 or p_longitude > 180 then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'INVALID_COORDINATES', 'message', 'Invalid GPS coordinates.'));
  end if;

  if p_gps_accuracy is null or p_gps_accuracy <= 0 or p_gps_accuracy > v_company.max_gps_accuracy_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'POOR_GPS_ACCURACY', 'message', 'GPS accuracy is too low. Please move to an open area and retry.'));
  end if;

  v_distance := private.haversine_meters(p_latitude, p_longitude, v_company.office_latitude, v_company.office_longitude);
  if v_distance > v_company.office_radius_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_GEOFENCE', 'message', 'You are outside the office attendance area.'));
  end if;

  if exists (select 1 from public.attendance_sessions where scheduled_shift_id = p_scheduled_shift_id and check_in_at is not null) then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DUPLICATE_CHECK_IN', 'message', 'You have already checked in for this shift.'));
  end if;

  -- Validate QR only after all other checks pass so failed GPS/window attempts do not burn a valid QR token
  if v_company.require_qr_attendance or coalesce(trim(p_qr_token), '') <> '' then
    v_qr_res := public.validate_qr(p_qr_token, 'check_in');
    if (v_qr_res->>'success')::boolean is not true then
      return v_qr_res;
    end if;
    v_method := 'qr_gps';
  end if;

  if p_is_mock_location then
    v_risk_flags := v_risk_flags || '["mock_location"]'::jsonb;
    v_needs_review := true;
  end if;

  if p_client_captured_at is not null and abs(extract(epoch from (v_now - p_client_captured_at))) > 300 then
    v_risk_flags := v_risk_flags || '["clock_skew"]'::jsonb;
    v_needs_review := true;
  end if;

  if v_now > (v_shift.starts_at + make_interval(mins => v_tpl.grace_minutes)) then
    v_late_minutes := floor(extract(epoch from (v_now - v_shift.starts_at)) / 60)::integer;
  end if;

  v_status := case
    when v_needs_review then 'needs_review'::public.attendance_status
    when v_late_minutes > 0 then 'late'::public.attendance_status
    else 'present'::public.attendance_status
  end;

  insert into public.attendance_sessions (
    company_id, scheduled_shift_id, employee_id, check_in_at, late_minutes, status, needs_review
  )
  values (
    v_emp.company_id, p_scheduled_shift_id, v_uid, v_now, v_late_minutes, v_status, v_needs_review
  )
  returning id into v_session_id;

  insert into public.attendance_events (
    company_id, attendance_session_id, employee_id, event_type, recorded_at, client_captured_at,
    latitude, longitude, gps_accuracy, distance_from_office, method, device_id, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session_id, v_uid, 'check_in', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, v_method, v_device_id, p_selfie_storage_path, v_risk_flags, p_idempotency_key
  );

  if v_needs_review then
    insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
    values (
      v_emp.company_id, v_uid, 'attendance_anomaly', 'medium',
      jsonb_build_object('session_id', v_session_id, 'risk_flags', v_risk_flags, 'distance_meters', round(v_distance::numeric, 2))
    );
  end if;

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object(
      'session_id', v_session_id,
      'check_in_at', v_now,
      'status', v_status,
      'late_minutes', v_late_minutes,
      'distance_meters', round(v_distance::numeric, 2),
      'needs_review', v_needs_review
    ),
    'error', null
  );
end;
$$;

create or replace function public.check_out(
  p_scheduled_shift_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_gps_accuracy double precision,
  p_client_captured_at timestamptz default null,
  p_selfie_storage_path text default null,
  p_is_mock_location boolean default false,
  p_idempotency_key uuid default null,
  p_installation_id uuid default null,
  p_qr_token text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_now timestamptz := now();
  v_emp public.profiles%rowtype;
  v_company public.companies%rowtype;
  v_shift public.scheduled_shifts%rowtype;
  v_session public.attendance_sessions%rowtype;
  v_existing_event public.attendance_events%rowtype;
  v_device_id uuid;
  v_qr_res jsonb;
  v_method text := 'gps';
  v_distance double precision;
  v_early_leave integer := 0;
  v_risk_flags jsonb := '[]'::jsonb;
  v_needs_review boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  if p_idempotency_key is not null then
    select * into v_existing_event from public.attendance_events where idempotency_key = p_idempotency_key;
    if found then
      return jsonb_build_object('success', true, 'data', jsonb_build_object('session_id', v_existing_event.attendance_session_id, 'idempotent', true), 'error', null);
    end if;
  end if;

  select * into v_emp from public.profiles where id = v_uid and is_active = true;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Active employee profile not found.'));
  end if;

  select * into v_company from public.companies where id = v_emp.company_id;

  if p_installation_id is not null then
    select id into v_device_id from public.device_registrations
    where employee_id = v_uid and installation_id = p_installation_id and revoked_at is null
    limit 1;
    if v_device_id is null then
      insert into public.security_events (company_id, employee_id, event_type, severity, metadata)
      values (v_emp.company_id, v_uid, 'device_not_authorized', 'high', jsonb_build_object('installation_id', p_installation_id));
      return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DEVICE_NOT_AUTHORIZED', 'message', 'This device is not registered or has been revoked.'));
    end if;
    update public.device_registrations set last_seen_at = v_now where id = v_device_id;
  end if;

  if v_company.require_qr_attendance and coalesce(trim(p_qr_token), '') = '' then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'QR_REQUIRED', 'message', 'Dynamic QR scan is required for attendance.'));
  end if;

  select * into v_shift from public.scheduled_shifts where id = p_scheduled_shift_id and employee_id = v_uid;
  if not found then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'SHIFT_NOT_FOUND', 'message', 'Scheduled shift not found.'));
  end if;

  select * into v_session from public.attendance_sessions where scheduled_shift_id = p_scheduled_shift_id and employee_id = v_uid;
  if not found or v_session.check_in_at is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'NO_CHECK_IN', 'message', 'You must check in before checking out.'));
  end if;

  if v_session.check_out_at is not null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'DUPLICATE_CHECK_OUT', 'message', 'You have already checked out for this shift.'));
  end if;

  if p_gps_accuracy is null or p_gps_accuracy <= 0 or p_gps_accuracy > v_company.max_gps_accuracy_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'POOR_GPS_ACCURACY', 'message', 'GPS accuracy is too low. Please retry.'));
  end if;

  v_distance := private.haversine_meters(p_latitude, p_longitude, v_company.office_latitude, v_company.office_longitude);
  if v_distance > v_company.office_radius_meters then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'OUTSIDE_GEOFENCE', 'message', 'You are outside the office attendance area.'));
  end if;

  if v_company.require_qr_attendance or coalesce(trim(p_qr_token), '') <> '' then
    v_qr_res := public.validate_qr(p_qr_token, 'check_out');
    if (v_qr_res->>'success')::boolean is not true then
      return v_qr_res;
    end if;
    v_method := 'qr_gps';
  end if;

  if p_is_mock_location then
    v_risk_flags := v_risk_flags || '["mock_location"]'::jsonb;
    v_needs_review := true;
  end if;

  if v_now < v_shift.ends_at then
    v_early_leave := floor(extract(epoch from (v_shift.ends_at - v_now)) / 60)::integer;
  end if;

  update public.attendance_sessions
  set
    check_out_at = v_now,
    early_leave_minutes = v_early_leave,
    needs_review = v_session.needs_review or v_needs_review,
    status = case when (v_session.needs_review or v_needs_review) then 'needs_review'::public.attendance_status else v_session.status end
  where id = v_session.id;

  insert into public.attendance_events (
    company_id, attendance_session_id, employee_id, event_type, recorded_at, client_captured_at,
    latitude, longitude, gps_accuracy, distance_from_office, method, device_id, selfie_storage_path, risk_flags, idempotency_key
  )
  values (
    v_emp.company_id, v_session.id, v_uid, 'check_out', v_now, p_client_captured_at,
    p_latitude, p_longitude, p_gps_accuracy, v_distance, v_method, v_device_id, p_selfie_storage_path, v_risk_flags, p_idempotency_key
  );

  return jsonb_build_object(
    'success', true,
    'data', jsonb_build_object(
      'session_id', v_session.id,
      'check_out_at', v_now,
      'early_leave_minutes', v_early_leave,
      'distance_meters', round(v_distance::numeric, 2)
    ),
    'error', null
  );
end;
$$;

create or replace function public.cleanup_expired_selfies(p_days integer default 90)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_id uuid := (select auth.uid());
  v_actor public.profiles%rowtype;
  v_deleted integer := 0;
begin
  if v_actor_id is null then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'UNAUTHORIZED', 'message', 'Authentication required.'));
  end if;

  select * into v_actor from public.profiles where id = v_actor_id and is_active = true;
  if not found or v_actor.role not in ('super_admin', 'hr_admin') then
    return jsonb_build_object('success', false, 'data', null, 'error', jsonb_build_object('code', 'FORBIDDEN', 'message', 'Insufficient permissions.'));
  end if;

  with expired as (
    delete from storage.objects o
    where o.bucket_id = 'attendance-selfies'
      and o.created_at < now() - make_interval(days => p_days)
      and exists (
        select 1 from public.profiles p
        where p.company_id = v_actor.company_id
          and (storage.foldername(o.name))[1] = p.id::text
      )
    returning o.name
  ),
  cleared as (
    update public.attendance_events e
    set selfie_storage_path = null
    from expired x
    where e.selfie_storage_path = x.name
    returning e.id
  )
  select count(*) into v_deleted from expired;

  insert into public.audit_logs (company_id, actor_id, action, table_name, changes)
  values (v_actor.company_id, v_actor_id, 'cleanup_expired_selfies', 'storage.objects', jsonb_build_object('deleted_count', v_deleted, 'retention_days', p_days));

  return jsonb_build_object('success', true, 'data', jsonb_build_object('deleted_count', v_deleted), 'error', null);
end;
$$;

revoke all on function public.cleanup_expired_selfies(integer) from public;
grant execute on function public.cleanup_expired_selfies(integer) to authenticated;
