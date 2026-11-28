-- 20261128001300_business_logic.sql — reglas de negocio en servidor (triggers + funciones RPC).
--
-- Códigos de error de negocio: SQLSTATE 'CL001' y el MENSAJE es la clave estable (p. ej. 'slot_unavailable').
-- Falta de permiso: SQLSTATE '42501'. El frontend y el agente IA deben reaccionar a estas claves.
--
-- Qué NUNCA hace la IA por su cuenta: el agente llama a estas mismas funciones con un JWT del alumno
-- firmado por el backend (claim actor_kind = 'ai_agent'); las reglas son idénticas a las de la UI.

-- =========================================================
-- Triggers de integridad
-- =========================================================

-- Evita cambios de rol/estado a quien no debe, y deja siempre al menos un director activo.
create function app.guard_profiles() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and not (app.is_service() or app.is_director()) then
    if new.id <> old.id or new.role <> old.role or new.is_active <> old.is_active
       or new.email <> old.email or new.deleted_at is distinct from old.deleted_at then
      raise exception 'only_director_can_change_roles' using errcode = '42501';
    end if;
  end if;
  if tg_op = 'UPDATE' and old.role = 'director'
     and (new.role <> 'director' or not new.is_active or new.deleted_at is not null)
     and not exists (select 1 from public.profiles p
                     where p.id <> old.id and p.role = 'director' and p.is_active and p.deleted_at is null) then
    raise exception 'last_director' using errcode = 'CL001';
  end if;
  return new;
end $$;
create trigger profiles_guard before update on public.profiles for each row execute function app.guard_profiles();

-- Borrado lógico reservado al director en las tablas indicadas (la secretaría tiene CRU, no D).
create function app.guard_soft_delete() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.deleted_at is distinct from old.deleted_at and not (app.is_service() or app.is_director()) then
    raise exception 'soft_delete_requires_director' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger instructors_guard_delete        before update on public.instructors        for each row execute function app.guard_soft_delete();
create trigger vehicles_guard_delete           before update on public.vehicles           for each row execute function app.guard_soft_delete();
create trigger vehicle_incidents_guard_delete  before update on public.vehicle_incidents  for each row execute function app.guard_soft_delete();
create trigger theory_access_guard_delete      before update on public.theory_access      for each row execute function app.guard_soft_delete();
create trigger theory_results_guard_delete     before update on public.theory_results     for each row execute function app.guard_soft_delete();
create trigger message_templates_guard_delete  before update on public.message_templates  for each row execute function app.guard_soft_delete();
create trigger price_items_guard_delete        before update on public.price_items        for each row execute function app.guard_soft_delete();

-- La secretaría solo puede editar el cuerpo de una plantilla.
create function app.guard_templates() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not (app.is_service() or app.is_director())
     and (new.code <> old.code or new.channel <> old.channel or new.meta_template_name is distinct from old.meta_template_name
          or new.is_active <> old.is_active) then
    raise exception 'secretaria_can_only_edit_template_body' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger message_templates_guard before update on public.message_templates for each row execute function app.guard_templates();

-- Al dar de alta un alumno: documentos obligatorios en 'missing' y acceso a teoría en 'pending'.
create function app.students_after_insert() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.documents (student_id, doc_type, status)
  select new.id, t, 'missing'
  from unnest(array['id_document','medical_certificate','dgt_fee_receipt','photo','enrollment_contract']::public.document_type[]) t;
  insert into public.theory_access (student_id, access_url)
  values (new.id, (select theory_platform_url from public.school_settings where id = 1));
  return new;
end $$;
create trigger students_after_insert after insert on public.students for each row execute function app.students_after_insert();

-- Pagos: coherencia con el cargo, autor no falsificable y número de recibo correlativo.
create sequence public.payments_receipt_seq;
create function app.payments_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.charge_id is not null
     and not exists (select 1 from public.charges c where c.id = new.charge_id and c.student_id = new.student_id) then
    raise exception 'charge_student_mismatch' using errcode = 'CL001';
  end if;
  if tg_op = 'INSERT' then
    if auth.uid() is not null then new.registered_by_profile_id := auth.uid(); end if;
    if new.receipt_number is null and new.method <> 'refund' then
      new.receipt_number := 'R-' || to_char(now() at time zone app.school_tz(), 'YYYY') || '-' ||
                            lpad(nextval('public.payments_receipt_seq')::text, 6, '0');
    end if;
  else
    -- La secretaría puede corregir importe/método el mismo día (lo limita la política RLS); el resto, solo el director.
    if new.student_id <> old.student_id
       or new.registered_by_profile_id <> old.registered_by_profile_id or new.receipt_number is distinct from old.receipt_number then
      if not (app.is_service() or app.is_director()) then
        raise exception 'payment_fields_locked' using errcode = '42501';
      end if;
    end if;
  end if;
  return new;
end $$;
create trigger payments_biu before insert or update on public.payments for each row execute function app.payments_biu();

-- Documentos: el alumno solo puede subir fichero y pasar a 'uploaded'.
create function app.documents_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and not (app.is_service() or app.is_staff()) then
    if new.student_id <> old.student_id or new.doc_type <> old.doc_type
       or new.reviewed_by_profile_id is distinct from old.reviewed_by_profile_id
       or new.reviewed_at is distinct from old.reviewed_at
       or new.rejection_reason is distinct from old.rejection_reason
       or new.deleted_at is distinct from old.deleted_at then
      raise exception 'document_review_fields_locked' using errcode = '42501';
    end if;
    if new.status <> 'uploaded' then
      raise exception 'student_can_only_upload' using errcode = '42501';
    end if;
  end if;
  if new.status = 'uploaded' and tg_op = 'INSERT' and auth.uid() is not null then
    new.uploaded_by_profile_id := auth.uid();
  elsif tg_op = 'UPDATE' and new.status = 'uploaded' and new.file_path is distinct from old.file_path and auth.uid() is not null then
    new.uploaded_by_profile_id := auth.uid();
  end if;
  if tg_op = 'UPDATE' and new.status in ('approved','rejected') and new.status <> old.status and auth.uid() is not null then
    new.reviewed_by_profile_id := auth.uid();
    new.reviewed_at := now();
  end if;
  return new;
end $$;
create trigger documents_biu before insert or update on public.documents for each row execute function app.documents_biu();

-- Lista de espera: el alumno solo puede apuntarse (waiting) y cancelar. SECURITY INVOKER a propósito:
-- current_user = 'authenticated' solo cuando el UPDATE lo hace el cliente directamente; si lo hace una
-- función del backend (p. ej. accept_waitlist_offer, que es SECURITY DEFINER) current_user es su propietario.
create function app.waitlist_entries_biu() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and current_user = 'authenticated' and not app.is_staff() then
    if new.student_id <> old.student_id or new.resulting_lesson_id is distinct from old.resulting_lesson_id
       or new.deleted_at is distinct from old.deleted_at or new.status <> 'cancelled' or old.status not in ('waiting','offered') then
      raise exception 'student_can_only_cancel_waitlist_entry' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;
create trigger waitlist_entries_biu before update on public.waitlist_entries for each row execute function app.waitlist_entries_biu();

-- Evaluaciones: coherentes con la práctica (mismo profesor y alumno, práctica realizada).
create function app.lesson_evaluations_biu() returns trigger language plpgsql security definer set search_path = '' as $$
declare l public.lessons;
begin
  select * into l from public.lessons where id = new.lesson_id;
  if l.id is null or l.status <> 'completed' then
    raise exception 'lesson_not_completed' using errcode = 'CL001';
  end if;
  if new.instructor_id <> l.instructor_id or new.student_id <> l.student_id then
    raise exception 'evaluation_lesson_mismatch' using errcode = 'CL001';
  end if;
  if tg_op = 'UPDATE' and new.lesson_id <> old.lesson_id then
    raise exception 'evaluation_lesson_locked' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger lesson_evaluations_biu before insert or update on public.lesson_evaluations for each row execute function app.lesson_evaluations_biu();

-- =========================================================
-- Prácticas: consumo de crédito (core/conventions.md, "Regla de consumo de crédito")
-- =========================================================
-- Interpretación del texto de core: una cancelación del alumno es "tardía" si ocurre con MENOS de
-- cancellation_notice_hours de antelación; solo entonces puede consumir crédito (según
-- late_cancellation_consumes_credit). Cancelar con antelación suficiente NUNCA consume.
create function app.compute_consumes_credit(l public.lessons) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare s public.school_settings;
begin
  select * into s from public.school_settings where id = 1;
  return case l.status
    when 'scheduled'           then null
    when 'completed'           then true
    when 'no_show'             then s.no_show_consumes_credit
    when 'cancelled_by_school' then false
    when 'cancelled_by_student' then
      case when l.cancelled_at > l.starts_at - make_interval(hours => s.cancellation_notice_hours)
           then s.late_cancellation_consumes_credit else false end
  end;
end $$;

create function app.lessons_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    if new.status is distinct from old.status then
      -- Una práctica cerrada solo la reabre/corrige el director (o el backend).
      if old.status <> 'scheduled' and not (app.is_director() or app.is_service()) then
        raise exception 'lesson_already_closed' using errcode = '42501';
      end if;
    else
      new.consumes_credit := old.consumes_credit;   -- no editable a mano
      if old.status <> 'scheduled' and (new.starts_at <> old.starts_at or new.ends_at <> old.ends_at
         or new.student_id <> old.student_id or new.instructor_id <> old.instructor_id) then
        raise exception 'lesson_already_closed' using errcode = 'CL001';
      end if;
    end if;
  end if;

  if tg_op = 'INSERT' or new.status is distinct from old.status then
    if new.status in ('completed','no_show') and new.starts_at > now() then
      raise exception 'lesson_not_started' using errcode = 'CL001';
    end if;
    if new.status in ('cancelled_by_student','cancelled_by_school') then
      new.cancelled_at := coalesce(new.cancelled_at, now());
      new.cancelled_by_profile_id := coalesce(new.cancelled_by_profile_id, auth.uid());
    elsif new.status = 'scheduled' then
      new.cancelled_at := null; new.cancelled_by_profile_id := null; new.cancellation_reason := null;
    end if;
    new.consumes_credit := app.compute_consumes_credit(new);
  end if;
  return new;
end $$;
create trigger lessons_biu before insert or update on public.lessons for each row execute function app.lessons_biu();

-- =========================================================
-- Huecos y vehículos
-- =========================================================

create function app.within_business_hours(p_start timestamptz, p_end timestamptz) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare bh jsonb; tz text := app.school_tz(); ls timestamp; le timestamp; d jsonb;
begin
  select business_hours into bh from public.school_settings where id = 1;
  if bh is null then return true; end if;
  ls := p_start at time zone tz; le := p_end at time zone tz;
  if ls::date <> le::date then return false; end if;
  d := bh -> (extract(isodow from ls)::int)::text;
  if d is null then return false; end if;      -- día sin horario = cerrado
  return ls::time >= (d ->> 'open')::time and le::time <= (d ->> 'close')::time;
end $$;

-- Tramos libres del profesor = (recurrente + extra) − bloqueos − prácticas programadas, dentro de [from,to).
create function app.instructor_free_ranges(p_instructor_id uuid, p_from timestamptz, p_to timestamptz)
returns tstzmultirange language plpgsql stable security definer set search_path = '' as $$
declare tz text := app.school_tz(); avail tstzmultirange; blocked tstzmultirange; busy tstzmultirange;
begin
  select coalesce(range_agg(r), '{}'::tstzmultirange) into avail from (
    select tstzrange((g.d + a.start_time) at time zone tz, (g.d + a.end_time) at time zone tz) as r
    from public.instructor_availability a
    cross join lateral generate_series(((p_from at time zone tz)::date - 1)::timestamp, ((p_to at time zone tz)::date + 1)::timestamp, interval '1 day') as g(d)
    where a.instructor_id = p_instructor_id and a.kind = 'recurring' and a.deleted_at is null
      and extract(isodow from g.d)::int = a.weekday
      and g.d::date >= a.valid_from and (a.valid_until is null or g.d::date <= a.valid_until)
    union all
    select tstzrange(a.starts_at, a.ends_at)
    from public.instructor_availability a
    where a.instructor_id = p_instructor_id and a.kind = 'extra' and a.deleted_at is null
  ) x;
  select coalesce(range_agg(tstzrange(a.starts_at, a.ends_at)), '{}'::tstzmultirange) into blocked
  from public.instructor_availability a
  where a.instructor_id = p_instructor_id and a.kind = 'block' and a.deleted_at is null;
  select coalesce(range_agg(tstzrange(l.starts_at, l.ends_at)), '{}'::tstzmultirange) into busy
  from public.lessons l
  where l.instructor_id = p_instructor_id and l.status = 'scheduled' and l.deleted_at is null
    and tstzrange(l.starts_at, l.ends_at) && tstzrange(p_from, p_to);
  return (avail - blocked - busy) * tstzmultirange(tstzrange(p_from, p_to));
end $$;

-- ¿Hay vehículos registrados (no inactivos) del tipo que exige el permiso?
create function app.vehicles_required(p_license public.license_type) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.vehicles v
                 where v.deleted_at is null and v.status <> 'inactive'
                   and v.vehicle_type = app.vehicle_type_for(p_license))
$$;

-- Vehículo libre en el tramo: preferencia = el del profesor, luego transmisión preferida del alumno.
create function app.find_free_vehicle(p_instructor_id uuid, p_start timestamptz, p_end timestamptz,
                                       p_license public.license_type, p_pref public.transmission)
returns uuid language sql stable security definer set search_path = '' as $$
  select v.id from public.vehicles v
  where v.deleted_at is null and v.status = 'available'
    and v.vehicle_type = app.vehicle_type_for(p_license)
    and not exists (select 1 from public.lessons l
                    where l.vehicle_id = v.id and l.status = 'scheduled' and l.deleted_at is null
                      and tstzrange(l.starts_at, l.ends_at) && tstzrange(p_start, p_end))
  order by (v.id = (select i.default_vehicle_id from public.instructors i where i.id = p_instructor_id)) desc nulls last,
           (v.transmission = p_pref) desc nulls last, v.plate
  limit 1
$$;

-- Huecos reservables. Alumno: solo los suyos (permiso, ventana de reserva). Staff: todos (alumno opcional).
create function public.get_available_slots(p_from timestamptz, p_to timestamptz,
                                           p_student_id uuid default null, p_instructor_id uuid default null)
returns table (instructor_id uuid, starts_at timestamptz, ends_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.user_role := app.my_role();
  st public.students; s public.school_settings; dur interval; i record; fr tstzrange; t timestamptz;
begin
  if r is null or r = 'profesor' then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into s from public.school_settings where id = 1;
  if r = 'alumno' then
    if p_student_id is not null and p_student_id <> app.my_student_id() then
      raise exception 'forbidden' using errcode = '42501';
    end if;
    if not s.student_self_booking_enabled then raise exception 'self_booking_disabled' using errcode = 'CL001'; end if;
    select * into st from public.students where id = app.my_student_id();
    p_to := least(p_to, now() + make_interval(days => s.booking_window_days));
  elsif p_student_id is not null then
    select * into st from public.students where id = p_student_id and deleted_at is null;
  end if;
  if p_to - p_from > interval '31 days' then raise exception 'range_too_large' using errcode = 'CL001'; end if;
  p_from := greatest(p_from, now());
  if p_to <= p_from then return; end if;
  dur := make_interval(mins => s.default_lesson_minutes);

  for i in
    select ins.id, ins.default_vehicle_id from public.instructors ins
    where ins.is_active and ins.deleted_at is null
      and (p_instructor_id is null or ins.id = p_instructor_id)
      and (st.id is null or st.license_type = any (ins.license_types))
    order by ins.last_name, ins.first_name
  loop
    for fr in select unnest(app.instructor_free_ranges(i.id, p_from, p_to)) loop
      t := lower(fr);
      while t + dur <= upper(fr) loop
        if t >= p_from
           and app.within_business_hours(t, t + dur)
           and (st.id is null or not exists (select 1 from public.lessons l
                  where l.student_id = st.id and l.status = 'scheduled' and l.deleted_at is null
                    and tstzrange(l.starts_at, l.ends_at) && tstzrange(t, t + dur)))
           and (st.id is null or not app.vehicles_required(st.license_type)
                or app.find_free_vehicle(i.id, t, t + dur, st.license_type, st.transmission_preference) is not null)
        then
          instructor_id := i.id; starts_at := t; ends_at := t + dur;
          return next;
        end if;
        t := t + dur;
      end loop;
    end loop;
  end loop;
end $$;

-- =========================================================
-- Reservar / cancelar / cerrar
-- =========================================================

-- Núcleo compartido. p_mode: 'staff' (sin límites de alumno), 'student' (todas las reglas), 'waitlist'.
create function app.create_lesson(p_student_id uuid, p_instructor_id uuid, p_starts_at timestamptz,
                                  p_vehicle_id uuid, p_pickup text, p_source public.booking_source, p_mode text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  s public.school_settings; st public.students; ins public.instructors; v_end timestamptz;
  v_vehicle uuid := p_vehicle_id; v_pack uuid; v_id uuid;
begin
  select * into s from public.school_settings where id = 1;
  select * into st from public.students where id = p_student_id and deleted_at is null;
  if st.id is null then raise exception 'student_not_found' using errcode = 'CL001'; end if;
  if st.status in ('dropped','licensed') or (st.status = 'paused' and p_mode <> 'staff') then
    raise exception 'student_not_bookable' using errcode = 'CL001';
  end if;
  select * into ins from public.instructors where id = p_instructor_id and deleted_at is null and is_active;
  if ins.id is null then raise exception 'instructor_not_available' using errcode = 'CL001'; end if;
  if not (st.license_type = any (ins.license_types)) then raise exception 'instructor_license_mismatch' using errcode = 'CL001'; end if;
  if p_starts_at <= now() then raise exception 'slot_in_the_past' using errcode = 'CL001'; end if;
  v_end := p_starts_at + make_interval(mins => s.default_lesson_minutes);

  if p_mode = 'student' then
    if not s.student_self_booking_enabled then raise exception 'self_booking_disabled' using errcode = 'CL001'; end if;
    if p_starts_at > now() + make_interval(days => s.booking_window_days) then
      raise exception 'outside_booking_window' using errcode = 'CL001';
    end if;
    if not (app.instructor_free_ranges(p_instructor_id, p_starts_at, v_end) @> tstzrange(p_starts_at, v_end))
       or not app.within_business_hours(p_starts_at, v_end) then
      raise exception 'slot_unavailable' using errcode = 'CL001';
    end if;
  end if;
  if p_mode in ('student','waitlist') then
    if (select count(*) from public.lessons l where l.student_id = st.id and l.status = 'scheduled'
          and l.deleted_at is null and l.starts_at > now()) >= s.max_active_bookings_per_student then
      raise exception 'max_active_bookings_reached' using errcode = 'CL001';
    end if;
  end if;

  if v_vehicle is null then
    v_vehicle := app.find_free_vehicle(p_instructor_id, p_starts_at, v_end, st.license_type, st.transmission_preference);
    if v_vehicle is null and app.vehicles_required(st.license_type) then
      raise exception 'no_vehicle_available' using errcode = 'CL001';
    end if;
  end if;

  -- Bono con créditos libres (descontando prácticas ya reservadas): la reserva NO consume crédito.
  select pk.id into v_pack from public.lesson_packs pk
  where pk.student_id = st.id and pk.deleted_at is null
    and (pk.expires_at is null or pk.expires_at >= (p_starts_at at time zone app.school_tz())::date)
    and pk.lessons_total > (select count(*) from public.lessons l
                            where l.pack_id = pk.id and l.deleted_at is null
                              and (l.consumes_credit is true or l.status = 'scheduled'))
  order by pk.expires_at nulls last, pk.purchased_at limit 1;

  begin
    insert into public.lessons (student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at, status,
                                pickup_location, booking_source, booked_by_profile_id)
    values (st.id, p_instructor_id, v_vehicle, v_pack, p_starts_at, v_end, 'scheduled',
            p_pickup, p_source, auth.uid())
    returning id into v_id;
  exception when exclusion_violation then
    raise exception 'slot_unavailable' using errcode = 'CL001';
  end;
  return v_id;
end $$;

create function public.book_lesson(p_student_id uuid, p_instructor_id uuid, p_starts_at timestamptz,
                                   p_vehicle_id uuid default null, p_pickup_location text default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare r public.user_role := app.my_role();
begin
  if r in ('director','secretaria') then
    return app.create_lesson(p_student_id, p_instructor_id, p_starts_at, p_vehicle_id, p_pickup_location,
                             r::text::public.booking_source, 'staff');
  elsif r = 'alumno' and p_student_id = app.my_student_id() then
    return app.create_lesson(p_student_id, p_instructor_id, p_starts_at, p_vehicle_id, p_pickup_location,
                             case when app.actor_kind() = 'ai_agent' then 'ai_agent'::public.booking_source
                                  else 'alumno_portal'::public.booking_source end, 'student');
  end if;
  raise exception 'forbidden' using errcode = '42501';
end $$;

-- Devuelve si la cancelación consume crédito (para avisar al alumno).
create function public.cancel_lesson(p_lesson_id uuid, p_reason text default null)
returns boolean language plpgsql security definer set search_path = '' as $$
declare r public.user_role := app.my_role(); l public.lessons; v_new public.lesson_status;
begin
  select * into l from public.lessons where id = p_lesson_id and deleted_at is null for update;
  if l.id is null then raise exception 'lesson_not_found' using errcode = 'CL001'; end if;
  if r in ('director','secretaria') then v_new := 'cancelled_by_school';
  elsif r = 'alumno' and l.student_id = app.my_student_id() then v_new := 'cancelled_by_student';
  else raise exception 'forbidden' using errcode = '42501';
  end if;
  if l.status <> 'scheduled' then raise exception 'lesson_not_scheduled' using errcode = 'CL001'; end if;
  if l.starts_at <= now() then raise exception 'lesson_already_started' using errcode = 'CL001'; end if;
  update public.lessons set status = v_new, cancellation_reason = p_reason, cancelled_at = now()
  where id = l.id returning consumes_credit into l.consumes_credit;
  return coalesce(l.consumes_credit, false);
end $$;

-- Cierre de práctica (profesor: solo las suyas; staff: todas). Estados permitidos: completed / no_show.
create function public.close_lesson(p_lesson_id uuid, p_status public.lesson_status, p_late_minutes integer default null)
returns boolean language plpgsql security definer set search_path = '' as $$
declare r public.user_role := app.my_role(); l public.lessons;
begin
  if p_status not in ('completed','no_show') then raise exception 'invalid_close_status' using errcode = 'CL001'; end if;
  select * into l from public.lessons where id = p_lesson_id and deleted_at is null for update;
  if l.id is null then raise exception 'lesson_not_found' using errcode = 'CL001'; end if;
  if not (r in ('director','secretaria') or (r = 'profesor' and l.instructor_id = app.my_instructor_id())) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if l.status <> 'scheduled' then raise exception 'lesson_not_scheduled' using errcode = 'CL001'; end if;
  -- PRO-004: el profesor cierra desde starts_at hasta 48 h después; pasado el plazo, solo secretaría/director.
  if r = 'profesor' and l.starts_at + interval '48 hours' < now() then
    raise exception 'close_window_expired' using errcode = 'CL001';
  end if;
  update public.lessons set status = p_status, late_minutes = p_late_minutes
  where id = l.id returning consumes_credit into l.consumes_credit;
  return coalesce(l.consumes_credit, false);
end $$;

-- =========================================================
-- Lista de espera
-- =========================================================

-- Staff/backend: avisa a un alumno de una oferta. Devuelve el token EN CLARO una sola vez; en BD solo su hash.
create function public.create_waitlist_offer_recipient(p_offer_id uuid, p_entry_id uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare o public.waitlist_offers; e public.waitlist_entries; v_token text; v_id uuid;
begin
  if not (app.is_staff() or app.is_service()) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into o from public.waitlist_offers where id = p_offer_id and deleted_at is null for update;
  select * into e from public.waitlist_entries where id = p_entry_id and deleted_at is null for update;
  if o.id is null or e.id is null then raise exception 'not_found' using errcode = 'CL001'; end if;
  if o.status <> 'open' or o.expires_at <= now() then raise exception 'offer_not_open' using errcode = 'CL001'; end if;
  if e.status not in ('waiting','offered') then raise exception 'entry_not_waiting' using errcode = 'CL001'; end if;
  v_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');   -- 244 bits aleatorios
  insert into public.waitlist_offer_recipients (offer_id, entry_id, token_hash)
  values (o.id, e.id, encode(sha256(convert_to(v_token, 'utf8')), 'hex'));
  update public.waitlist_entries set status = 'offered' where id = e.id;
  return v_token;
end $$;

-- Aceptar una oferta con el token del enlace. No lanza error por "llegar tarde": devuelve el resultado.
-- result: booked | too_late | expired | unavailable | invalid
create function public.accept_waitlist_offer(p_token text)
returns table (result text, lesson_id uuid) language plpgsql security definer set search_path = '' as $$
declare rcp public.waitlist_offer_recipients; o public.waitlist_offers; e public.waitlist_entries; v_lesson uuid;
begin
  if not (app.is_alumno() or app.is_service()) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into rcp from public.waitlist_offer_recipients
  where token_hash = encode(sha256(convert_to(coalesce(p_token, ''), 'utf8')), 'hex') and deleted_at is null;
  if rcp.id is null then return query select 'invalid'::text, null::uuid; return; end if;
  select * into e from public.waitlist_entries where id = rcp.entry_id;
  if app.is_alumno() and e.student_id <> app.my_student_id() then
    return query select 'invalid'::text, null::uuid; return;           -- token ajeno: indistinguible de inexistente
  end if;
  select * into o from public.waitlist_offers where id = rcp.offer_id for update;   -- serializa a los aspirantes
  select * into rcp from public.waitlist_offer_recipients where id = rcp.id for update;
  if rcp.status in ('too_late','expired') then return query select rcp.status::text, null::uuid; return; end if;
  if rcp.status <> 'notified' then return query select 'invalid'::text, null::uuid; return; end if;   -- ya usado/rechazado
  if o.status = 'filled' then
    update public.waitlist_offer_recipients set status = 'too_late', responded_at = now() where id = rcp.id;
    return query select 'too_late'::text, null::uuid; return;
  end if;
  if o.status <> 'open' or o.expires_at <= now() then
    update public.waitlist_offer_recipients set status = 'expired', responded_at = now() where id = rcp.id;
    return query select 'expired'::text, null::uuid; return;
  end if;

  begin
    v_lesson := app.create_lesson(e.student_id, o.instructor_id, o.starts_at, o.vehicle_id, null, 'waitlist', 'waitlist');
  exception when sqlstate 'CL001' then
    return query select 'unavailable'::text, null::uuid; return;      -- p. ej. ya tiene otra práctica a esa hora
  end;
  update public.waitlist_offer_recipients set status = 'accepted', responded_at = now() where id = rcp.id;
  update public.waitlist_offers set status = 'filled', filled_lesson_id = v_lesson where id = o.id;
  update public.waitlist_entries set status = 'booked', resulting_lesson_id = v_lesson where id = e.id;
  update public.waitlist_offer_recipients set status = 'too_late', responded_at = now()
  where offer_id = o.id and status = 'notified';
  update public.waitlist_entries set status = 'waiting'
  where status = 'offered' and id in (select entry_id from public.waitlist_offer_recipients where offer_id = o.id)
    and id <> e.id;
  return query select 'booked'::text, v_lesson;
end $$;

-- Para el cron de n8n (service_role): caduca ofertas vencidas y devuelve a la cola a quienes no respondieron.
create function public.expire_waitlist_offers() returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  if not (app.is_service() or app.is_director()) then raise exception 'forbidden' using errcode = '42501'; end if;
  with exp as (
    update public.waitlist_offers set status = 'expired'
    where status = 'open' and expires_at <= now() and deleted_at is null returning id),
  rc as (
    update public.waitlist_offer_recipients r set status = 'expired', responded_at = now()
    where r.status = 'notified' and r.offer_id in (select id from exp) returning r.entry_id),
  ent as (
    update public.waitlist_entries set status = 'waiting'
    where status = 'offered' and id in (select entry_id from rc) returning id)
  select count(*) into n from exp;
  return n;
end $$;

-- =========================================================
-- Edición acotada de datos propios (alumno / profesor)
-- =========================================================

create function public.update_my_contact(p_phone text default null, p_email text default null,
                                         p_address text default null, p_city text default null,
                                         p_postal_code text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if app.my_student_id() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.students set
    phone = coalesce(p_phone, phone), email = coalesce(p_email, email), address = coalesce(p_address, address),
    city = coalesce(p_city, city), postal_code = coalesce(p_postal_code, postal_code)
  where id = app.my_student_id();
end $$;

create function public.update_my_instructor_profile(p_phone text default null, p_color text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if app.my_instructor_id() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.instructors set phone = coalesce(p_phone, phone), color = coalesce(p_color, color)
  where id = app.my_instructor_id();
end $$;

-- Documentación de las RPC (aparece en docs/database/REFERENCE.md)
comment on function public.get_available_slots(timestamptz, timestamptz, uuid, uuid) is 'Huecos reservables en [from,to] (máx. 31 días). Alumno: solo los suyos (permiso, ventana de reserva). Staff: todos; p_student_id opcional filtra por permiso. Profesor: no permitido.';
comment on function public.book_lesson(uuid, uuid, timestamptz, uuid, text) is 'Reserva una práctica validando todas las reglas. Alumno/IA: solo para sí mismo, con todas las reglas. Staff: sin ventana ni límite ni disponibilidad. No consume crédito. Devuelve el id de la práctica.';
comment on function public.cancel_lesson(uuid, text) is 'Cancela una práctica programada y futura (alumno: la suya; staff: cualquiera). Devuelve si consume crédito.';
comment on function public.close_lesson(uuid, public.lesson_status, integer) is 'Cierra una práctica ya empezada como completed o no_show (profesor: las suyas hasta 48 h tras starts_at, PRO-004; staff: todas, sin plazo). Devuelve si consume crédito.';
comment on function public.create_waitlist_offer_recipient(uuid, uuid) is 'Staff/backend: avisa a una entrada de lista de espera de una oferta abierta. Devuelve el token EN CLARO una sola vez; en BD solo su hash.';
comment on function public.accept_waitlist_offer(text) is 'Alumno (o backend) acepta una oferta con el token del enlace. Devuelve (result, lesson_id); result: booked | too_late | expired | unavailable | invalid.';
comment on function public.expire_waitlist_offers() is 'Para el cron (service_role): caduca ofertas vencidas y devuelve a la cola a quienes no respondieron. Devuelve cuántas ofertas caducó.';
comment on function public.update_my_contact(text, text, text, text, text) is 'El alumno actualiza su teléfono, email y dirección (solo los parámetros no nulos).';
comment on function public.update_my_instructor_profile(text, text) is 'El profesor actualiza su teléfono y color de calendario.';
