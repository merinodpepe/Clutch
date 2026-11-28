-- 20261128120600_functions.sql
-- Capa 7: funciones y triggers de negocio. Todas SECURITY DEFINER con search_path vacío,
-- REVOKE EXECUTE ... FROM public/anon/authenticated + GRANT explícito.
-- Errores: errcode CL4xx + HINT con clave máquina (ver docs/database/README.md).
-- Misma validación para UI y agente IA (el agente usa el JWT del alumno + claim actor_kind=ai_agent).

-- ============================================================
-- A. Reglas de calendario
-- ============================================================

-- Horario del centro (business_hours): {"1":{"open":"09:00","close":"20:00"},...}; null/{} = sin restricción.
create or replace function public.school_is_open(p_starts_at timestamptz, p_ends_at timestamptz)
returns boolean
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_tz text := public.school_timezone();
  v_bh jsonb;
  v_day jsonb;
  v_ls timestamp := p_starts_at at time zone public.school_timezone();
  v_le timestamp := p_ends_at at time zone public.school_timezone();
begin
  select s.business_hours into v_bh from public.school_settings s where s.deleted_at is null limit 1;
  if v_bh is null or v_bh = '{}'::jsonb then return true; end if;
  if v_ls::date <> v_le::date then return false; end if;
  v_day := v_bh -> (extract(isodow from v_ls)::int)::text;
  if v_day is null or jsonb_typeof(v_day) <> 'object' then return false; end if;
  return v_ls::time >= (v_day ->> 'open')::time and v_le::time <= (v_day ->> 'close')::time;
end;
$$;

-- Hueco dentro de la disponibilidad: (recurrente | extra) y sin solape con ningún block.
create or replace function public.instructor_is_available(p_instructor_id uuid, p_starts_at timestamptz, p_ends_at timestamptz)
returns boolean
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_tz text := public.school_timezone();
  v_ls timestamp := p_starts_at at time zone public.school_timezone();
  v_le timestamp := p_ends_at at time zone public.school_timezone();
begin
  if exists (select 1 from public.instructor_availability a
             where a.instructor_id = p_instructor_id and a.kind = 'block' and a.deleted_at is null
               and tstzrange(a.starts_at, a.ends_at, '[)') && tstzrange(p_starts_at, p_ends_at, '[)')) then
    return false;
  end if;
  if exists (select 1 from public.instructor_availability a
             where a.instructor_id = p_instructor_id and a.kind = 'extra' and a.deleted_at is null
               and a.starts_at <= p_starts_at and a.ends_at >= p_ends_at) then
    return true;
  end if;
  if v_ls::date <> v_le::date then return false; end if;
  return exists (select 1 from public.instructor_availability a
                 where a.instructor_id = p_instructor_id and a.kind = 'recurring' and a.deleted_at is null
                   and a.weekday = extract(isodow from v_ls)::int
                   and v_ls::time >= a.start_time and v_le::time <= a.end_time
                   and (a.valid_from is null or a.valid_from <= v_ls::date)
                   and (a.valid_until is null or a.valid_until >= v_ls::date));
end;
$$;

-- Regla de consumo de crédito (core/conventions.md). null para scheduled.
create or replace function public.lesson_consumes_credit(
  p_status public.lesson_status, p_starts_at timestamptz, p_cancelled_at timestamptz)
returns boolean
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_set public.school_settings%rowtype;
begin
  select * into v_set from public.school_settings s where s.deleted_at is null limit 1;
  if not found then
    perform public.clutch_error('CL422', 'settings_missing', 'Falta la configuración de la autoescuela (school_settings)');
  end if;
  return case p_status
    when 'completed' then true
    when 'no_show' then v_set.no_show_consumes_credit
    when 'cancelled_by_student' then
      -- cancelación tardía = quedaba menos de cancellation_notice_hours
      ((p_starts_at - coalesce(p_cancelled_at, now())) < make_interval(hours => v_set.cancellation_notice_hours))
      and v_set.late_cancellation_consumes_credit
    when 'cancelled_by_school' then false
    else null
  end;
end;
$$;

-- ============================================================
-- B. Triggers de negocio
-- ============================================================

-- Calcula consumes_credit y datos de cancelación al cambiar el estado.
create or replace function public.lessons_compute()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'scheduled' then
      if new.status in ('cancelled_by_student', 'cancelled_by_school') then
        new.cancelled_at := coalesce(new.cancelled_at, now());
      end if;
      new.consumes_credit := public.lesson_consumes_credit(new.status, new.starts_at, new.cancelled_at);
    end if;
    return new;
  end if;
  if new.status is distinct from old.status then
    if new.status in ('cancelled_by_student', 'cancelled_by_school') then
      new.cancelled_at := coalesce(case when old.status in ('cancelled_by_student', 'cancelled_by_school')
                                        then old.cancelled_at end, now());
      new.cancelled_by_profile_id := coalesce(new.cancelled_by_profile_id, auth.uid());
    elsif new.status = 'scheduled' then
      new.cancelled_at := null; new.cancelled_by_profile_id := null; new.cancellation_reason := null;
    end if;
    new.consumes_credit := public.lesson_consumes_credit(new.status, new.starts_at, new.cancelled_at);
  end if;
  return new;
end;
$$;

-- Integridad de una práctica scheduled: profesor activo y habilitado, vehículo disponible, bono del alumno.
create or replace function public.lessons_validate()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_instr public.instructors%rowtype;
  v_license public.license_type;
  v_vehicle_status public.vehicle_status;
  v_vehicle_deleted timestamptz;
  v_pack_student uuid;
begin
  if new.status <> 'scheduled' or new.deleted_at is not null then return new; end if;
  if tg_op = 'UPDATE' and old.status = 'scheduled'
     and old.student_id = new.student_id and old.instructor_id = new.instructor_id
     and old.vehicle_id is not distinct from new.vehicle_id and old.pack_id is not distinct from new.pack_id then
    return new;
  end if;
  select * into v_instr from public.instructors i where i.id = new.instructor_id;
  if not found or v_instr.deleted_at is not null or not v_instr.is_active then
    perform public.clutch_error('CL422', 'instructor_inactive', 'El profesor no está activo');
  end if;
  select s.license_type into v_license from public.students s where s.id = new.student_id and s.deleted_at is null;
  if not found then
    perform public.clutch_error('CL404', 'not_found', 'Alumno no encontrado');
  end if;
  if not (v_license = any (v_instr.license_types)) then
    perform public.clutch_error('CL422', 'instructor_license_mismatch', 'El profesor no imparte el permiso del alumno');
  end if;
  if new.vehicle_id is not null then
    select v.status, v.deleted_at into v_vehicle_status, v_vehicle_deleted from public.vehicles v where v.id = new.vehicle_id;
    if not found or v_vehicle_deleted is not null or v_vehicle_status <> 'available' then
      perform public.clutch_error('CL422', 'vehicle_unavailable', 'El vehículo no está disponible');
    end if;
  end if;
  if new.pack_id is not null then
    select p.student_id into v_pack_student from public.lesson_packs p where p.id = new.pack_id and p.deleted_at is null;
    if not found or v_pack_student <> new.student_id then
      perform public.clutch_error('CL422', 'pack_invalid', 'El bono no pertenece al alumno');
    end if;
  end if;
  return new;
end;
$$;

-- Recibo correlativo R-000001 (global: una BD por autoescuela).
create or replace function public.payments_assign_receipt()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare v_next integer;
begin
  if new.receipt_number is null then
    perform pg_advisory_xact_lock(hashtextextended('clutch.receipt_number', 0));
    select coalesce(max(substring(p.receipt_number from '^R-(\d+)$')::int), 0) + 1 into v_next from public.payments p;
    new.receipt_number := 'R-' || lpad(v_next::text, 6, '0');
  end if;
  return new;
end;
$$;

-- Coherencia evaluación <-> práctica.
create or replace function public.lesson_evaluations_validate()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare v_lesson public.lessons%rowtype;
begin
  select * into v_lesson from public.lessons l where l.id = new.lesson_id and l.deleted_at is null;
  if not found then
    perform public.clutch_error('CL404', 'not_found', 'Práctica no encontrada');
  end if;
  if v_lesson.instructor_id <> new.instructor_id or v_lesson.student_id <> new.student_id then
    perform public.clutch_error('CL422', 'evaluation_mismatch', 'La evaluación debe coincidir con el profesor y alumno de la práctica');
  end if;
  if tg_op = 'INSERT' and v_lesson.status <> 'completed' then
    perform public.clutch_error('CL422', 'evaluation_requires_completed', 'Solo se evalúan prácticas completed');
  end if;
  return new;
end;
$$;

-- Evento student.created: documentos obligatorios 'missing' + theory_access 'pending'.
create or replace function public.student_created()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.documents (student_id, doc_type, status)
  select new.id, t, 'missing'
  from unnest(array['id_document', 'medical_certificate', 'dgt_fee_receipt', 'photo', 'enrollment_contract']::public.document_type[]) t;
  insert into public.theory_access (student_id, status) values (new.id, 'pending')
  on conflict (student_id) do nothing;
  return new;
end;
$$;

-- Al crear la autoescuela se crea su configuración por defecto.
create or replace function public.school_created()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.school_settings default values;
  return new;
end;
$$;

-- ============================================================
-- C. Auditoría genérica (ENT-AUD)
-- ============================================================
create or replace function public._audit_snapshot(p_table text, p_row jsonb)
returns jsonb
language sql immutable set search_path = ''
as $$
  select case p_table
    when 'school_settings' then p_row - array['id', 'created_at', 'updated_at']
    when 'price_items' then p_row - array['id', 'created_at', 'updated_at']
    else (select coalesce(jsonb_object_agg(k, p_row -> k), '{}'::jsonb)
          from unnest(case p_table
            when 'lessons' then array['status','starts_at','ends_at','student_id','instructor_id','vehicle_id','pack_id',
                                      'late_minutes','consumes_credit','cancellation_reason','booking_source','deleted_at']
            when 'payments' then array['student_id','charge_id','amount_cents','method','paid_at','receipt_number','deleted_at']
            when 'charges' then array['student_id','price_item_id','concept','amount_cents','due_date','deleted_at']
            when 'profiles' then array['role','is_active','deleted_at']
            when 'students' then array['status','deleted_at']
            when 'documents' then array['student_id','doc_type','status','deleted_at']
            else array[]::text[] end) k)
  end
$$;

create or replace function public.audit_row_change()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_entity public.entity_ref := tg_argv[0]::public.entity_ref;
  v_prefix text := tg_argv[1];
  v_before jsonb;
  v_after jsonb := public._audit_snapshot(tg_table_name, to_jsonb(new));
  v_action text;
begin
  if tg_op = 'INSERT' then
    if tg_table_name in ('students', 'documents') then return new; end if;
    v_action := v_prefix || '.create';
  else
    v_before := public._audit_snapshot(tg_table_name, to_jsonb(old));
    if v_before is not distinct from v_after then return new; end if;
    if new.deleted_at is distinct from old.deleted_at and new.deleted_at is not null then
      v_action := v_prefix || '.delete';
    elsif tg_table_name = 'lessons' and (to_jsonb(new) ->> 'status') is distinct from (to_jsonb(old) ->> 'status') then
      v_action := case when (to_jsonb(new) ->> 'status') in ('cancelled_by_student', 'cancelled_by_school') then 'lesson.cancel'
                       when (to_jsonb(new) ->> 'status') in ('completed', 'no_show') then 'lesson.close'
                       else 'lesson.status_change' end;
    elsif tg_table_name = 'profiles' and (to_jsonb(new) ->> 'role') is distinct from (to_jsonb(old) ->> 'role') then
      v_action := 'user.role_change';
    elsif tg_table_name = 'profiles' and (to_jsonb(new) ->> 'is_active') is distinct from (to_jsonb(old) ->> 'is_active') then
      v_action := 'user.activation_change';
    elsif tg_table_name = 'students' then
      v_action := 'student.status_change';
    elsif tg_table_name = 'documents' then
      v_action := 'document.status_change';
    else
      v_action := v_prefix || '.update';
    end if;
  end if;
  insert into public.audit_log (actor_profile_id, actor_kind, action, entity, entity_id, before, after)
  values (auth.uid(), public.current_actor_kind(), v_action, v_entity, new.id, v_before, v_after);
  return new;
end;
$$;

-- ============================================================
-- D. Triggers: creación
-- ============================================================
create trigger trg_15_receipt before insert on public.payments
  for each row execute function public.payments_assign_receipt();
create trigger trg_20_compute before insert or update on public.lessons
  for each row execute function public.lessons_compute();
create trigger trg_30_validate before insert or update on public.lessons
  for each row execute function public.lessons_validate();
create trigger trg_40_validate before insert or update on public.lesson_evaluations
  for each row execute function public.lesson_evaluations_validate();
create trigger trg_50_student_created after insert on public.students
  for each row execute function public.student_created();
create trigger trg_50_school_created after insert on public.schools
  for each row execute function public.school_created();

create trigger trg_95_audit after insert or update on public.lessons
  for each row execute function public.audit_row_change('les', 'lesson');
create trigger trg_95_audit after insert or update on public.payments
  for each row execute function public.audit_row_change('pay', 'payment');
create trigger trg_95_audit after insert or update on public.charges
  for each row execute function public.audit_row_change('chg', 'charge');
create trigger trg_95_audit after insert or update on public.profiles
  for each row execute function public.audit_row_change('usr', 'user');
create trigger trg_95_audit after insert or update on public.school_settings
  for each row execute function public.audit_row_change('set', 'settings');
create trigger trg_95_audit after insert or update on public.price_items
  for each row execute function public.audit_row_change('prc', 'price');
create trigger trg_95_audit after update on public.students
  for each row execute function public.audit_row_change('stu', 'student');
create trigger trg_95_audit after update on public.documents
  for each row execute function public.audit_row_change('doc', 'document');

-- ============================================================
-- E. Funciones de negocio (API)
-- ============================================================

-- book_lesson: reserva una práctica. NO toca créditos. Devuelve el id de la práctica.
--  alumno (o agente IA con su JWT): p_student_id null; reglas completas de ENT-SET.
--  director/secretaría: p_student_id obligatorio; puede fijar p_ends_at; no se exige disponibilidad
--  del profesor (sí horario del centro, solapamientos, permiso, vehículo).
create or replace function public.book_lesson(
  p_student_id uuid,
  p_instructor_id uuid,
  p_starts_at timestamptz,
  p_ends_at timestamptz default null,
  p_vehicle_id uuid default null,
  p_pack_id uuid default null,
  p_pickup_location text default null)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_role public.app_role := public.current_app_role();
  v_student_id uuid;
  v_student public.students%rowtype;
  v_instr public.instructors%rowtype;
  v_set public.school_settings%rowtype;
  v_pack public.lesson_packs%rowtype;
  v_pack_id uuid;
  v_vehicle_id uuid := p_vehicle_id;
  v_ends timestamptz;
  v_source public.booking_source;
  v_date date;
  v_lesson_id uuid;
begin
  if v_uid is null or v_role is null then
    perform public.clutch_error('CL401', 'not_authenticated', 'Debes iniciar sesión con un usuario activo');
  end if;
  if p_instructor_id is null or p_starts_at is null then
    perform public.clutch_error('CL422', 'missing_parameters', 'Faltan profesor u hora de inicio');
  end if;
  if v_role = 'alumno' then
    v_student_id := public.current_student_id();
    if v_student_id is null or (p_student_id is not null and p_student_id <> v_student_id) then
      perform public.clutch_error('CL403', 'forbidden', 'Solo puedes reservar para ti');
    end if;
  elsif v_role in ('director', 'secretaria') then
    if p_student_id is null then
      perform public.clutch_error('CL422', 'student_required', 'Indica el alumno');
    end if;
    v_student_id := p_student_id;
  else
    perform public.clutch_error('CL403', 'forbidden', 'Tu rol no puede reservar prácticas');
  end if;

  select * into v_student from public.students s where s.id = v_student_id and s.deleted_at is null for update;
  if not found then
    perform public.clutch_error('CL404', 'not_found', 'Alumno no encontrado');
  end if;
  select * into v_set from public.school_settings s where s.deleted_at is null limit 1;
  if not found then
    perform public.clutch_error('CL422', 'settings_missing', 'Falta la configuración de la autoescuela');
  end if;

  if v_role = 'alumno' then
    if not v_set.student_self_booking_enabled then
      perform public.clutch_error('CL422', 'self_booking_disabled', 'La autoescuela no permite reservar desde el portal');
    end if;
    if v_student.status not in ('active', 'ready_for_exam') then
      perform public.clutch_error('CL422', 'student_not_active', 'Tu ficha no permite reservar prácticas');
    end if;
    v_ends := p_starts_at + make_interval(mins => v_set.default_lesson_minutes);
    v_source := case when coalesce(auth.jwt() ->> 'actor_kind', '') = 'ai_agent'
                     then 'ai_agent'::public.booking_source else 'alumno_portal'::public.booking_source end;
  else
    if v_student.status = 'dropped' then
      perform public.clutch_error('CL422', 'student_not_active', 'El alumno está de baja');
    end if;
    v_ends := coalesce(p_ends_at, p_starts_at + make_interval(mins => v_set.default_lesson_minutes));
    v_source := case when v_role = 'director' then 'director'::public.booking_source else 'secretaria'::public.booking_source end;
  end if;

  if v_ends <= p_starts_at then
    perform public.clutch_error('CL422', 'invalid_interval', 'La hora de fin debe ser posterior al inicio');
  end if;
  if p_starts_at <= now() then
    perform public.clutch_error('CL422', 'booking_in_past', 'No se puede reservar en el pasado');
  end if;

  if v_role = 'alumno' then
    if p_starts_at > now() + make_interval(days => v_set.booking_window_days) then
      perform public.clutch_error('CL422', 'booking_window_exceeded', 'Fuera de la ventana de reserva permitida');
    end if;
    if (select count(*) from public.lessons l
        where l.student_id = v_student_id and l.status = 'scheduled' and l.deleted_at is null
          and l.starts_at > now()) >= v_set.max_active_bookings_per_student then
      perform public.clutch_error('CL422', 'max_active_bookings', 'Has alcanzado el máximo de reservas activas');
    end if;
  end if;

  select * into v_instr from public.instructors i where i.id = p_instructor_id and i.deleted_at is null;
  if not found or not v_instr.is_active then
    perform public.clutch_error('CL422', 'instructor_inactive', 'El profesor no está disponible');
  end if;
  if not (v_student.license_type = any (v_instr.license_types)) then
    perform public.clutch_error('CL422', 'instructor_license_mismatch', 'El profesor no imparte tu permiso');
  end if;

  if not public.school_is_open(p_starts_at, v_ends) then
    perform public.clutch_error('CL422', 'outside_business_hours', 'Fuera del horario de la autoescuela');
  end if;
  if v_role = 'alumno' and not public.instructor_is_available(p_instructor_id, p_starts_at, v_ends) then
    perform public.clutch_error('CL422', 'outside_availability', 'El profesor no tiene disponibilidad en ese horario');
  end if;

  -- Solapamientos (mensajes claros; el exclusion constraint es la red de seguridad ante carreras).
  if exists (select 1 from public.lessons l where l.instructor_id = p_instructor_id and l.status = 'scheduled'
             and l.deleted_at is null and tstzrange(l.starts_at, l.ends_at, '[)') && tstzrange(p_starts_at, v_ends, '[)')) then
    perform public.clutch_error('CL409', 'instructor_overlap', 'El profesor ya tiene una práctica en ese horario');
  end if;
  if exists (select 1 from public.lessons l where l.student_id = v_student_id and l.status = 'scheduled'
             and l.deleted_at is null and tstzrange(l.starts_at, l.ends_at, '[)') && tstzrange(p_starts_at, v_ends, '[)')) then
    perform public.clutch_error('CL409', 'student_overlap', 'El alumno ya tiene una práctica en ese horario');
  end if;

  if v_vehicle_id is not null then
    if not exists (select 1 from public.vehicles v where v.id = v_vehicle_id and v.deleted_at is null and v.status = 'available') then
      perform public.clutch_error('CL422', 'vehicle_unavailable', 'El vehículo no está disponible');
    end if;
    if exists (select 1 from public.lessons l where l.vehicle_id = v_vehicle_id and l.status = 'scheduled'
               and l.deleted_at is null and tstzrange(l.starts_at, l.ends_at, '[)') && tstzrange(p_starts_at, v_ends, '[)')) then
      perform public.clutch_error('CL409', 'vehicle_overlap', 'El vehículo ya está ocupado en ese horario');
    end if;
  elsif v_instr.default_vehicle_id is not null then
    -- vehículo habitual del profesor si está disponible y libre; si no, sin vehículo asignado
    if exists (select 1 from public.vehicles v where v.id = v_instr.default_vehicle_id and v.deleted_at is null and v.status = 'available')
       and not exists (select 1 from public.lessons l where l.vehicle_id = v_instr.default_vehicle_id and l.status = 'scheduled'
                       and l.deleted_at is null and tstzrange(l.starts_at, l.ends_at, '[)') && tstzrange(p_starts_at, v_ends, '[)')) then
      v_vehicle_id := v_instr.default_vehicle_id;
    end if;
  end if;

  -- Bono: el indicado (validado) o el más antiguo vigente con créditos libres. No consume nada.
  v_date := (p_starts_at at time zone public.school_timezone())::date;
  if p_pack_id is not null then
    select * into v_pack from public.lesson_packs p where p.id = p_pack_id and p.deleted_at is null;
    if not found or v_pack.student_id <> v_student_id then
      perform public.clutch_error('CL422', 'pack_invalid', 'El bono no pertenece al alumno');
    end if;
    if v_pack.expires_at is not null and v_pack.expires_at < v_date then
      perform public.clutch_error('CL422', 'pack_expired', 'El bono está caducado');
    end if;
    if v_pack.lessons_total - public.pack_consumed(v_pack.id) - public.pack_scheduled(v_pack.id) <= 0 then
      perform public.clutch_error('CL422', 'pack_exhausted', 'El bono no tiene créditos libres');
    end if;
    v_pack_id := v_pack.id;
  else
    select p.id into v_pack_id from public.lesson_packs p
    where p.student_id = v_student_id and p.deleted_at is null
      and (p.expires_at is null or p.expires_at >= v_date)
      and p.lessons_total - public.pack_consumed(p.id) - public.pack_scheduled(p.id) > 0
    order by p.purchased_at, p.created_at
    limit 1;
  end if;

  begin
    insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status,
                                pickup_location, booking_source, booked_by_profile_id)
    values (v_student_id, p_instructor_id, v_vehicle_id, v_pack_id, p_starts_at, v_ends, 'scheduled',
            p_pickup_location, v_source, v_uid)
    returning id into v_lesson_id;
  exception when exclusion_violation then
    perform public.clutch_error('CL409', 'slot_taken', 'Ese hueco acaba de ocuparse');
  end;
  return v_lesson_id;
end;
$$;

-- Acceso común a cancelar/previsualizar: alumno solo la suya; staff cualquiera.
create or replace function public._lesson_for_cancel(p_lesson_id uuid)
returns public.lessons
language plpgsql security definer set search_path = ''
as $$
declare
  v_role public.app_role := public.current_app_role();
  v_l public.lessons%rowtype;
begin
  if auth.uid() is null or v_role is null then
    perform public.clutch_error('CL401', 'not_authenticated', 'Debes iniciar sesión con un usuario activo');
  end if;
  if v_role not in ('alumno', 'director', 'secretaria') then
    perform public.clutch_error('CL403', 'forbidden', 'Tu rol no puede cancelar prácticas');
  end if;
  select * into v_l from public.lessons l where l.id = p_lesson_id and l.deleted_at is null for update;
  if not found or (v_role = 'alumno' and v_l.student_id is distinct from public.current_student_id()) then
    perform public.clutch_error('CL404', 'not_found', 'Práctica no encontrada');
  end if;
  if v_l.status <> 'scheduled' then
    perform public.clutch_error('CL422', 'lesson_not_scheduled', 'La práctica ya no está programada');
  end if;
  return v_l;
end;
$$;

-- Avisa antes de cancelar: ¿es cancelación tardía y consumiría crédito?
create or replace function public.cancellation_preview(p_lesson_id uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_l public.lessons := public._lesson_for_cancel(p_lesson_id);
  v_set public.school_settings%rowtype;
begin
  select * into v_set from public.school_settings s where s.deleted_at is null limit 1;
  return jsonb_build_object(
    'lesson_id', v_l.id,
    'notice_hours', v_set.cancellation_notice_hours,
    'is_late', (v_l.starts_at - now()) < make_interval(hours => v_set.cancellation_notice_hours),
    'would_consume_credit', public.lesson_consumes_credit('cancelled_by_student', v_l.starts_at, now()));
end;
$$;

-- cancel_lesson: alumno (cancelled_by_student) o staff (cancelled_by_school; p_by_student=true => por alumno).
create or replace function public.cancel_lesson(p_lesson_id uuid, p_reason text default null, p_by_student boolean default false)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_role public.app_role := public.current_app_role();
  v_l public.lessons := public._lesson_for_cancel(p_lesson_id);
  v_by_student boolean := (v_role = 'alumno') or coalesce(p_by_student, false);
  v_status public.lesson_status;
  v_consumes boolean;
begin
  if v_role = 'alumno' and v_l.starts_at <= now() then
    perform public.clutch_error('CL422', 'lesson_started', 'No se puede cancelar una práctica ya empezada');
  end if;
  v_status := case when v_by_student then 'cancelled_by_student'::public.lesson_status
                   else 'cancelled_by_school'::public.lesson_status end;
  update public.lessons set status = v_status, cancellation_reason = p_reason,
         cancelled_at = now(), cancelled_by_profile_id = auth.uid()
  where id = p_lesson_id
  returning consumes_credit into v_consumes;
  return jsonb_build_object('lesson_id', p_lesson_id, 'status', v_status, 'consumes_credit', v_consumes);
end;
$$;

-- close_lesson: profesor (suya, desde starts_at hasta 48 h tras ends_at) o staff.
create or replace function public.close_lesson(p_lesson_id uuid, p_status public.lesson_status, p_late_minutes integer default null)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_role public.app_role := public.current_app_role();
  v_l public.lessons%rowtype;
  v_consumes boolean;
begin
  if auth.uid() is null or v_role is null then
    perform public.clutch_error('CL401', 'not_authenticated', 'Debes iniciar sesión con un usuario activo');
  end if;
  if v_role not in ('profesor', 'director', 'secretaria') then
    perform public.clutch_error('CL403', 'forbidden', 'Tu rol no puede cerrar prácticas');
  end if;
  if p_status not in ('completed', 'no_show') then
    perform public.clutch_error('CL422', 'invalid_status', 'Solo se puede cerrar como completed o no_show');
  end if;
  if p_late_minutes is not null and p_late_minutes < 0 then
    perform public.clutch_error('CL422', 'invalid_late_minutes', 'Los minutos de retraso no pueden ser negativos');
  end if;
  select * into v_l from public.lessons l where l.id = p_lesson_id and l.deleted_at is null for update;
  if not found or (v_role = 'profesor' and v_l.instructor_id is distinct from public.current_instructor_id()) then
    perform public.clutch_error('CL404', 'not_found', 'Práctica no encontrada');
  end if;
  if v_l.status <> 'scheduled' and not (v_role <> 'profesor' and v_l.status in ('completed', 'no_show')) then
    perform public.clutch_error('CL422', 'lesson_not_scheduled', 'La práctica ya está cerrada o cancelada');
  end if;
  if now() < v_l.starts_at then
    perform public.clutch_error('CL422', 'lesson_not_started', 'La práctica aún no ha empezado');
  end if;
  if v_role = 'profesor' and now() > v_l.ends_at + interval '48 hours' then
    perform public.clutch_error('CL403', 'close_window_expired', 'Han pasado más de 48 h: solo secretaría/director pueden cerrarla');
  end if;
  -- El trigger lessons_compute aplica la regla de consumo (conventions.md) con school_settings.
  update public.lessons set status = p_status, late_minutes = coalesce(p_late_minutes, late_minutes)
  where id = p_lesson_id
  returning consumes_credit into v_consumes;
  return jsonb_build_object('lesson_id', p_lesson_id, 'status', p_status, 'consumes_credit', v_consumes);
end;
$$;

-- ============================================================
-- F. Lista de espera (tokens de un solo uso; solo se guarda sha256)
-- ============================================================
create or replace function public._token_hash(p_token text)
returns text
language sql immutable set search_path = ''
as $$ select encode(sha256(convert_to(p_token, 'UTF8')), 'hex') $$;

-- Vuelve a 'waiting' las entradas 'offered' que ya no tienen ninguna oferta abierta pendiente.
create or replace function public._waitlist_release_entries(p_entry_ids uuid[])
returns void
language sql security definer set search_path = ''
as $$
  update public.waitlist_entries e set status = 'waiting'
  where e.id = any (p_entry_ids) and e.status = 'offered'
    and not exists (select 1 from public.waitlist_offer_recipients r
                    join public.waitlist_offers o on o.id = r.offer_id
                    where r.entry_id = e.id and r.status = 'notified' and o.status = 'open');
$$;

-- Staff (o backend): crea el destinatario y devuelve el token en claro UNA sola vez.
create or replace function public.create_waitlist_offer_recipient(p_offer_id uuid, p_entry_id uuid)
returns table (recipient_id uuid, token text)
language plpgsql security definer set search_path = ''
as $$
declare
  v_offer public.waitlist_offers%rowtype;
  v_entry public.waitlist_entries%rowtype;
  v_instr public.instructors%rowtype;
  v_license public.license_type;
  v_set public.school_settings%rowtype;
  v_token text;
begin
  if auth.uid() is null then
    if not public.is_service_caller() then
      perform public.clutch_error('CL401', 'not_authenticated', 'Debes iniciar sesión');
    end if;
  elsif not public.is_staff() then
    perform public.clutch_error('CL403', 'forbidden', 'Solo secretaría o dirección pueden crear ofertas');
  end if;
  select * into v_offer from public.waitlist_offers o where o.id = p_offer_id and o.deleted_at is null for update;
  if not found then
    perform public.clutch_error('CL404', 'not_found', 'Oferta no encontrada');
  end if;
  if v_offer.status <> 'open' or v_offer.expires_at <= now() or v_offer.starts_at <= now() then
    perform public.clutch_error('CL410', 'offer_closed', 'La oferta ya no está abierta');
  end if;
  select * into v_entry from public.waitlist_entries e where e.id = p_entry_id and e.deleted_at is null for update;
  if not found or v_entry.status not in ('waiting', 'offered') then
    perform public.clutch_error('CL422', 'entry_not_waiting', 'La entrada no está en espera');
  end if;
  select * into v_instr from public.instructors i where i.id = v_offer.instructor_id;
  select s.license_type into v_license from public.students s where s.id = v_entry.student_id and s.deleted_at is null;
  if not found or not (v_license = any (v_instr.license_types)) then
    perform public.clutch_error('CL422', 'instructor_license_mismatch', 'El profesor no imparte el permiso del alumno');
  end if;
  select * into v_set from public.school_settings s where s.deleted_at is null limit 1;
  if v_set.waitlist_assignment_mode = 'priority_order' and exists (
       select 1 from public.waitlist_offer_recipients r
       where r.offer_id = p_offer_id and r.status = 'notified' and r.deleted_at is null) then
    perform public.clutch_error('CL422', 'previous_recipient_pending', 'En modo priority_order hay un destinatario pendiente de responder');
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  begin
    insert into public.waitlist_offer_recipients (offer_id, entry_id, token_hash, status)
    values (p_offer_id, p_entry_id, public._token_hash(v_token), 'notified')
    returning id into recipient_id;
  exception when unique_violation then
    perform public.clutch_error('CL422', 'recipient_exists', 'El alumno ya fue avisado de esta oferta');
  end;
  update public.waitlist_entries set status = 'offered' where id = p_entry_id and status = 'waiting';
  token := v_token;
  return next;
end;
$$;

-- Consulta pública (anon) por token: qué hueco se ofrece. No expone datos personales.
create or replace function public.get_waitlist_offer_by_token(p_token text)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_rcpt public.waitlist_offer_recipients%rowtype;
  v_offer public.waitlist_offers%rowtype;
  v_instr_name text;
  v_school text;
begin
  select * into v_rcpt from public.waitlist_offer_recipients r
  where r.token_hash = public._token_hash(coalesce(p_token, '')) and r.deleted_at is null;
  if not found then
    perform public.clutch_error('CL404', 'token_invalid', 'Enlace no válido');
  end if;
  select * into v_offer from public.waitlist_offers o where o.id = v_rcpt.offer_id;
  select i.first_name into v_instr_name from public.instructors i where i.id = v_offer.instructor_id;
  select s.name into v_school from public.schools s where s.deleted_at is null limit 1;
  return jsonb_build_object(
    'recipient_status', v_rcpt.status,
    'offer_status', v_offer.status,
    'starts_at', v_offer.starts_at,
    'ends_at', v_offer.ends_at,
    'expires_at', v_offer.expires_at,
    'instructor_first_name', v_instr_name,
    'school_name', v_school,
    'available', v_rcpt.status = 'notified' and v_offer.status = 'open'
                 and v_offer.expires_at > now() and v_offer.starts_at > now());
end;
$$;

-- Acepta la oferta (anon con token). first_come: el primero crea la práctica; el resto pasa a too_late.
-- Devuelve jsonb {result: accepted|too_late|expired|cancelled}. Token inválido => CL404; ya usado => CL410.
create or replace function public.accept_waitlist_offer(p_token text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_hash text := public._token_hash(coalesce(p_token, ''));
  v_rcpt public.waitlist_offer_recipients%rowtype;
  v_offer public.waitlist_offers%rowtype;
  v_entry public.waitlist_entries%rowtype;
  v_student public.students%rowtype;
  v_set public.school_settings%rowtype;
  v_lesson_id uuid;
  v_pack_id uuid;
  v_date date;
begin
  select * into v_rcpt from public.waitlist_offer_recipients r where r.token_hash = v_hash and r.deleted_at is null;
  if not found then
    perform public.clutch_error('CL404', 'token_invalid', 'Enlace no válido');
  end if;
  -- Orden de bloqueo: oferta, luego destinatario (serializa a los aspirantes).
  select * into v_offer from public.waitlist_offers o where o.id = v_rcpt.offer_id for update;
  select * into v_rcpt from public.waitlist_offer_recipients r where r.id = v_rcpt.id for update;

  if v_rcpt.status in ('accepted', 'declined') then
    perform public.clutch_error('CL410', 'token_used', 'Este enlace ya se ha utilizado');
  end if;
  if v_rcpt.status = 'expired' then
    return jsonb_build_object('result', 'expired');
  end if;
  if v_rcpt.status = 'too_late' then
    return jsonb_build_object('result', 'too_late');
  end if;

  if v_offer.status = 'filled' then
    update public.waitlist_offer_recipients set status = 'too_late', responded_at = now() where id = v_rcpt.id;
    perform public._waitlist_release_entries(array[v_rcpt.entry_id]);
    return jsonb_build_object('result', 'too_late');
  end if;
  if v_offer.status = 'cancelled' then
    update public.waitlist_offer_recipients set status = 'expired', responded_at = now() where id = v_rcpt.id;
    perform public._waitlist_release_entries(array[v_rcpt.entry_id]);
    return jsonb_build_object('result', 'cancelled');
  end if;
  if v_offer.status = 'expired' or v_offer.expires_at <= now() or v_offer.starts_at <= now() then
    update public.waitlist_offers set status = 'expired' where id = v_offer.id and status = 'open';
    update public.waitlist_offer_recipients set status = 'expired', responded_at = now()
    where offer_id = v_offer.id and status = 'notified';
    perform public._waitlist_release_entries(array(select r.entry_id from public.waitlist_offer_recipients r where r.offer_id = v_offer.id));
    return jsonb_build_object('result', 'expired');
  end if;

  select * into v_entry from public.waitlist_entries e where e.id = v_rcpt.entry_id for update;
  if v_entry.deleted_at is not null or v_entry.status not in ('waiting', 'offered') then
    update public.waitlist_offer_recipients set status = 'expired', responded_at = now() where id = v_rcpt.id;
    return jsonb_build_object('result', 'expired');
  end if;
  select * into v_student from public.students s where s.id = v_entry.student_id and s.deleted_at is null for update;
  select * into v_set from public.school_settings s where s.deleted_at is null limit 1;
  if not found or v_student.id is null or v_student.status not in ('active', 'ready_for_exam') then
    perform public.clutch_error('CL422', 'student_not_active', 'La ficha del alumno no permite reservar');
  end if;
  if (select count(*) from public.lessons l
      where l.student_id = v_student.id and l.status = 'scheduled' and l.deleted_at is null
        and l.starts_at > now()) >= v_set.max_active_bookings_per_student then
    perform public.clutch_error('CL422', 'max_active_bookings', 'Has alcanzado el máximo de reservas activas');
  end if;
  if exists (select 1 from public.lessons l where l.student_id = v_student.id and l.status = 'scheduled'
             and l.deleted_at is null and tstzrange(l.starts_at, l.ends_at, '[)') && tstzrange(v_offer.starts_at, v_offer.ends_at, '[)')) then
    perform public.clutch_error('CL409', 'student_overlap', 'Ya tienes una práctica en ese horario');
  end if;

  v_date := (v_offer.starts_at at time zone public.school_timezone())::date;
  select p.id into v_pack_id from public.lesson_packs p
  where p.student_id = v_student.id and p.deleted_at is null
    and (p.expires_at is null or p.expires_at >= v_date)
    and p.lessons_total - public.pack_consumed(p.id) - public.pack_scheduled(p.id) > 0
  order by p.purchased_at, p.created_at limit 1;

  begin
    insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status,
                                booking_source, booked_by_profile_id)
    values (v_student.id, v_offer.instructor_id, v_offer.vehicle_id, v_pack_id, v_offer.starts_at, v_offer.ends_at,
            'scheduled', 'waitlist', v_student.profile_id)
    returning id into v_lesson_id;
  exception when exclusion_violation then
    perform public.clutch_error('CL409', 'slot_taken', 'Ese hueco acaba de ocuparse');
  end;

  update public.waitlist_offer_recipients set status = 'accepted', responded_at = now() where id = v_rcpt.id;
  update public.waitlist_offers set status = 'filled', filled_lesson_id = v_lesson_id where id = v_offer.id;
  update public.waitlist_entries set status = 'booked', resulting_lesson_id = v_lesson_id where id = v_entry.id;
  update public.waitlist_offer_recipients set status = 'too_late', responded_at = now()
  where offer_id = v_offer.id and id <> v_rcpt.id and status = 'notified';
  perform public._waitlist_release_entries(array(select r.entry_id from public.waitlist_offer_recipients r
                                                 where r.offer_id = v_offer.id and r.id <> v_rcpt.id));
  return jsonb_build_object('result', 'accepted', 'lesson_id', v_lesson_id,
                            'starts_at', v_offer.starts_at, 'ends_at', v_offer.ends_at);
end;
$$;

-- Rechaza la oferta (anon con token).
create or replace function public.decline_waitlist_offer(p_token text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_rcpt public.waitlist_offer_recipients%rowtype;
begin
  select * into v_rcpt from public.waitlist_offer_recipients r
  where r.token_hash = public._token_hash(coalesce(p_token, '')) and r.deleted_at is null for update;
  if not found then
    perform public.clutch_error('CL404', 'token_invalid', 'Enlace no válido');
  end if;
  if v_rcpt.status <> 'notified' then
    perform public.clutch_error('CL410', 'token_used', 'Este enlace ya se ha utilizado');
  end if;
  update public.waitlist_offer_recipients set status = 'declined', responded_at = now() where id = v_rcpt.id;
  perform public._waitlist_release_entries(array[v_rcpt.entry_id]);
  return jsonb_build_object('result', 'declined');
end;
$$;

-- Backend (n8n/cron): caduca ofertas vencidas. Devuelve cuántas.
create or replace function public.expire_waitlist_offers()
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid;
  v_n integer := 0;
begin
  if not (auth.uid() is null and public.is_service_caller()) then
    perform public.clutch_error('CL403', 'forbidden', 'Solo el backend puede ejecutar esta función');
  end if;
  for v_id in
    update public.waitlist_offers set status = 'expired'
    where status = 'open' and (expires_at <= now() or starts_at <= now())
    returning id
  loop
    v_n := v_n + 1;
    update public.waitlist_offer_recipients set status = 'expired', responded_at = now()
    where offer_id = v_id and status = 'notified';
    perform public._waitlist_release_entries(array(select r.entry_id from public.waitlist_offer_recipients r where r.offer_id = v_id));
  end loop;
  return v_n;
end;
$$;

-- ============================================================
-- G. Privilegios de ejecución
-- ============================================================
do $$
declare f text;
begin
  -- internas / triggers: nadie
  foreach f in array array[
    'lessons_compute()','lessons_validate()','payments_assign_receipt()','lesson_evaluations_validate()',
    'student_created()','school_created()','_audit_snapshot(text,jsonb)','audit_row_change()','_token_hash(text)',
    '_waitlist_release_entries(uuid[])','_lesson_for_cancel(uuid)']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated, service_role', f);
  end loop;
  -- helpers de calendario/reglas: solo backend
  foreach f in array array['school_is_open(timestamptz,timestamptz)','instructor_is_available(uuid,timestamptz,timestamptz)',
    'lesson_consumes_credit(public.lesson_status,timestamptz,timestamptz)']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
  -- API autenticada
  foreach f in array array[
    'book_lesson(uuid,uuid,timestamptz,timestamptz,uuid,uuid,text)','cancel_lesson(uuid,text,boolean)',
    'cancellation_preview(uuid)','close_lesson(uuid,public.lesson_status,integer)',
    'create_waitlist_offer_recipient(uuid,uuid)']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
  -- API por token (anon)
  foreach f in array array['get_waitlist_offer_by_token(text)','accept_waitlist_offer(text)','decline_waitlist_offer(text)']
  loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to anon, authenticated, service_role', f);
  end loop;
  revoke all on function public.expire_waitlist_offers() from public, anon, authenticated;
  grant execute on function public.expire_waitlist_offers() to service_role;
end $$;
