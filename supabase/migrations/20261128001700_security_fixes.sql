-- 20261128001700_security_fixes.sql — correcciones de la auditoría de seguridad (informe Opus, 2026-11-28).
-- Las migraciones ya mergeadas son inmutables: todo va en esta nueva. IDs entre corchetes = hallazgo del informe.
--  A1 vehículo elegido por el alumno · M1/M2 carreras de reservas y bono · M3 recibo/external_ref/paid_at
--  M4 PII en audit_log · M5 bono ajeno y autoría de prácticas · M6 teléfono duplicado · B1 evaluaciones fuera de plazo
--  B2 revisión falsificada al subir documento · B3 Storage · B4 oferta con entrada cancelada · B5 mensajes del profesor
--  B7 límite de disponibilidad · B8 privilegios por defecto · Info: vistas con service_role

create or replace function app.create_lesson(p_student_id uuid, p_instructor_id uuid, p_starts_at timestamptz,
                                  p_vehicle_id uuid, p_pickup text, p_source public.booking_source, p_mode text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  s public.school_settings; st public.students; ins public.instructors; v_end timestamptz;
  v_vehicle uuid := p_vehicle_id; v_pack uuid; v_id uuid;
begin
  -- Serializa las reservas de un mismo alumno (límite de reservas y bono sin carreras).
  perform 1 from public.students where id = p_student_id for update;
  -- El alumno/IA/lista de espera NO elige vehículo: lo asigna el servidor con las mismas reglas que en la UI.
  if p_mode = 'student' then v_vehicle := null; end if;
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

create or replace function app.lessons_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and not app.is_service() then
    -- autoría y origen no falsificables por el cliente
    new.booked_by_profile_id := auth.uid();
    if app.is_staff() then new.booking_source := 'secretaria'; end if;
  end if;
  if new.pack_id is not null and not exists (select 1 from public.lesson_packs pk where pk.id = new.pack_id and pk.student_id = new.student_id) then
    raise exception 'pack_student_mismatch' using errcode = 'CL001';
  end if;
  if tg_op = 'UPDATE' then
    if new.status is distinct from old.status then
      -- Una práctica cerrada solo la reabre/corrige la secretaría (o el backend); queda en audit_log.
      if old.status <> 'scheduled' and not (app.is_staff() or app.is_service()) then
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
      new.cancelled_by_profile_id := case when app.is_service() then coalesce(new.cancelled_by_profile_id, auth.uid()) else auth.uid() end;
    elsif new.status = 'scheduled' then
      new.cancelled_at := null; new.cancelled_by_profile_id := null; new.cancellation_reason := null;
    end if;
    new.consumes_credit := app.compute_consumes_credit(new);
  end if;
  return new;
end $$;

create or replace function app.payments_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.charge_id is not null
     and not exists (select 1 from public.charges c where c.id = new.charge_id and c.student_id = new.student_id) then
    raise exception 'charge_student_mismatch' using errcode = 'CL001';
  end if;
  if tg_op = 'INSERT' then
    if not app.is_service() then
      -- recibo y referencia de pasarela los asigna el servidor; fecha de pago acotada
      new.receipt_number := null; new.external_ref := null;
      if new.paid_at < now() - interval '60 days' or new.paid_at > now() + interval '1 day' then
        raise exception 'paid_at_out_of_range' using errcode = 'CL001';
      end if;
    end if;
    if auth.uid() is not null then new.registered_by_profile_id := auth.uid(); end if;
    if new.receipt_number is null and new.method <> 'refund' then
      new.receipt_number := 'R-' || to_char(now() at time zone app.school_tz(), 'YYYY') || '-' ||
                            lpad(nextval('public.payments_receipt_seq')::text, 6, '0');
    end if;
  else
    -- Importe/método/anulación: los corrige la secretaría (queda en audit_log). Autor, alumno y recibo no se tocan.
    if new.student_id <> old.student_id
       or new.registered_by_profile_id <> old.registered_by_profile_id or new.receipt_number is distinct from old.receipt_number
       or new.external_ref is distinct from old.external_ref or new.paid_at is distinct from old.paid_at then
      if not app.is_service() then
        raise exception 'payment_fields_locked' using errcode = '42501';
      end if;
    end if;
  end if;
  return new;
end $$;

create or replace function app.documents_biu() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and not (app.is_service() or app.is_staff()) then
    new.reviewed_by_profile_id := null; new.reviewed_at := null; new.rejection_reason := null; new.expires_at := null;
  end if;
  if tg_op = 'UPDATE' and not (app.is_service() or app.is_staff()) then
    new.expires_at := old.expires_at;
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

create or replace function public.accept_waitlist_offer(p_token text)
returns table (result text, lesson_id uuid) language plpgsql security definer set search_path = '' as $$
declare rcp public.waitlist_offer_recipients; o public.waitlist_offers; e public.waitlist_entries; v_lesson uuid;
begin
  if not (app.is_alumno() or app.is_service()) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into rcp from public.waitlist_offer_recipients
  where token_hash = encode(sha256(convert_to(coalesce(p_token, ''), 'utf8')), 'hex') and deleted_at is null;
  if rcp.id is null then return query select 'invalid'::text, null::uuid; return; end if;
  select * into e from public.waitlist_entries where id = rcp.entry_id;
  if e.status in ('cancelled','expired') or e.deleted_at is not null then return query select 'invalid'::text, null::uuid; return; end if;   -- entrada cancelada o ya resuelta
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

create or replace function public.update_my_contact(p_phone text default null, p_email text default null,
                                         p_address text default null, p_city text default null,
                                         p_postal_code text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if app.my_student_id() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  -- El teléfono identifica al alumno ante el agente de WhatsApp: no puede coincidir con el de otro alumno.
  if p_phone is not null and exists (select 1 from public.students s where s.id <> app.my_student_id() and s.deleted_at is null
       and regexp_replace(s.phone, '\D', '', 'g') = regexp_replace(p_phone, '\D', '', 'g')) then
    raise exception 'phone_in_use' using errcode = 'CL001';
  end if;
  update public.students set
    phone = coalesce(p_phone, phone), email = coalesce(p_email, email), address = coalesce(p_address, address),
    city = coalesce(p_city, city), postal_code = coalesce(p_postal_code, postal_code)
  where id = app.my_student_id();
end $$;

-- ---------- Info: el backend (service_role) también ve las vistas filtradas por can_read_student ----------
create or replace function app.can_read_student(p_student_id uuid) returns boolean
language sql stable set search_path = '' as $$
  select app.is_service() or app.is_staff()
      or (app.is_alumno() and p_student_id = app.my_student_id())
      or (app.is_profesor() and app.instructor_has_student(p_student_id))
$$;

-- ---------- [M4] audit_log sin texto libre ni datos personales: listas blancas de columnas ----------
drop trigger school_profile_audit on public.school_profile;
drop trigger charges_audit        on public.charges;
drop trigger payments_audit       on public.payments;
drop trigger lessons_audit        on public.lessons;
create trigger school_profile_audit after insert or update on public.school_profile for each row execute function app.audit_row('name','timezone','deleted_at');
create trigger charges_audit  after insert or update on public.charges  for each row execute function app.audit_row('student_id','price_item_id','concept','amount_cents','due_date','deleted_at');
create trigger payments_audit after insert or update on public.payments for each row execute function app.audit_row('student_id','charge_id','amount_cents','method','paid_at','receipt_number','registered_by_profile_id','deleted_at');
create trigger lessons_audit  after insert or update on public.lessons  for each row execute function app.audit_row('student_id','instructor_id','vehicle_id','pack_id','starts_at','ends_at','status','booking_source','consumes_credit','deleted_at');

-- ---------- [B1] evaluaciones: el plazo de 48 h también aplica al crear ----------
drop policy evaluations_insert on public.lesson_evaluations;
create policy evaluations_insert on public.lesson_evaluations for insert to authenticated
  with check (instructor_id = app.my_instructor_id()
              and exists (select 1 from public.lessons l where l.id = lesson_id and l.ends_at + interval '48 hours' > now()));

-- ---------- [B5] el profesor no inyecta campos de pasarela en mensajes internos ----------
drop policy messages_insert on public.messages;
create policy messages_insert on public.messages for insert to authenticated
  with check (app.is_staff()
              or (app.is_profesor() and channel = 'internal' and direction = 'outbound'
                  and sent_by_profile_id = auth.uid() and recipient_profile_id is not null
                  and status = 'queued' and provider_message_id is null and sent_at is null
                  and related_entity is null and template_id is null and trigger = 'manual'));

-- ---------- [B7] límite de disponibilidad por profesor (evita DoS de get_available_slots) ----------
create function app.availability_limit() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.instructor_availability a
      where a.instructor_id = new.instructor_id and a.deleted_at is null) >= 400 then
    raise exception 'availability_limit_reached' using errcode = 'CL001';
  end if;
  return new;
end $$;
create trigger instructor_availability_limit before insert on public.instructor_availability
  for each row execute function app.availability_limit();

-- ---------- [B3] Storage: el alumno solo escribe en la ruta de un documento suyo no validado ----------
do $$
begin
  if to_regclass('storage.objects') is null then return; end if;
  drop policy if exists documents_student_insert on storage.objects;
  execute $p$create policy documents_student_insert on storage.objects for insert to authenticated
    with check (bucket_id = 'documents' and exists (select 1 from public.documents d
      where d.student_id = app.my_student_id() and d.deleted_at is null and d.status in ('missing','uploaded','rejected')
        and name = d.student_id::text || '/' || d.id::text))$p$;
  execute $p$create policy documents_student_update on storage.objects for update to authenticated
    using (bucket_id = 'documents' and exists (select 1 from public.documents d
      where d.student_id = app.my_student_id() and d.deleted_at is null and d.status in ('missing','rejected')
        and name = d.student_id::text || '/' || d.id::text))
    with check (bucket_id = 'documents' and name like app.my_student_id()::text || '/%')$p$;
end $$;

-- ---------- [B8] privilegios por defecto: lo futuro NO nace accesible ----------
alter default privileges in schema public revoke all on tables    from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon;
revoke usage on sequence public.payments_receipt_seq from authenticated;
