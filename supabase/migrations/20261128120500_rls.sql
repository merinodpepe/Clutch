-- 20261128120500_rls.sql
-- Capa 6: privilegios, RLS, triggers "guard" y vistas de columnas ocultas / campos públicos.
-- Modelo: una BD por autoescuela => las políticas filtran por rol y ámbito (all / own / rel),
-- sin school_id. Usuario inactivo o borrado => current_app_role() es null => sin acceso.
-- Borrado lógico: nadie recibe DELETE físico. El staff ve también filas borradas (necesario para que
-- UPDATE ... RETURNING de un soft delete no falle contra la política SELECT); profesor/alumno no.

-- ============================================================
-- 1. RLS activado en TODAS las tablas
-- ============================================================
do $$
declare t text;
begin
  foreach t in array array[
    'schools','profiles','school_settings','price_items','message_templates','vehicles','instructors',
    'leads','students','vehicle_incidents','instructor_availability','charges','lesson_packs','lessons',
    'messages','waitlist_entries','waitlist_offers','waitlist_offer_recipients','lesson_evaluations',
    'lesson_evaluation_items','payments','documents','theory_access','theory_results','exams','audit_log']
  loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- ============================================================
-- 2. Privilegios (mínimo privilegio). anon: nada. authenticated: sin DELETE.
-- ============================================================
revoke all on all tables in schema public from anon, authenticated;
grant all on all tables in schema public to service_role;

-- Las vistas derivadas (migración views) se re-conceden aquí porque el revoke anterior las incluye.
grant select on public.v_student_balance, public.v_pack_usage, public.v_charge_status, public.v_student_progress
  to authenticated;

grant select on
  public.schools, public.profiles, public.school_settings, public.price_items, public.message_templates,
  public.vehicles, public.instructors, public.leads, public.vehicle_incidents, public.instructor_availability,
  public.charges, public.lesson_packs, public.lessons, public.messages, public.waitlist_entries,
  public.waitlist_offers, public.lesson_evaluation_items, public.payments, public.documents,
  public.theory_access, public.theory_results, public.exams, public.audit_log
to authenticated;

-- Columnas ocultas: grants por columna (sin notes / internal_notes / token_hash).
grant select (id, profile_id, lead_id, first_name, last_name, national_id, birth_date, phone, email, address,
              city, postal_code, license_type, transmission_preference, status, enrolled_at,
              assigned_instructor_id, whatsapp_opt_in, created_at, updated_at, deleted_at)
  on public.students to authenticated;
grant select (id, lesson_id, instructor_id, student_id, overall_score, comment_for_student,
              ready_for_exam_proposed, created_at, updated_at, deleted_at)
  on public.lesson_evaluations to authenticated;
grant select (id, offer_id, entry_id, message_id, status, responded_at, created_at, updated_at, deleted_at)
  on public.waitlist_offer_recipients to authenticated;

grant insert on
  public.profiles, public.price_items, public.message_templates, public.students, public.leads,
  public.instructors, public.vehicles, public.vehicle_incidents, public.instructor_availability,
  public.lessons, public.waitlist_entries, public.waitlist_offers, public.lesson_evaluations,
  public.lesson_evaluation_items, public.lesson_packs, public.charges, public.payments, public.documents,
  public.theory_access, public.theory_results, public.exams, public.messages
to authenticated;

grant update on
  public.schools, public.profiles, public.school_settings, public.price_items, public.message_templates,
  public.students, public.leads, public.instructors, public.vehicles, public.vehicle_incidents,
  public.instructor_availability, public.lessons, public.waitlist_entries, public.waitlist_offers,
  public.lesson_evaluations, public.lesson_evaluation_items, public.lesson_packs, public.charges,
  public.payments, public.documents, public.theory_access, public.theory_results, public.exams
to authenticated;

-- ============================================================
-- 3. Funciones de apoyo a guards
-- ============================================================
create or replace function public._changed_outside(p_old jsonb, p_new jsonb, p_allowed text[])
returns boolean
language sql immutable set search_path = ''
as $$ select (p_old - p_allowed) is distinct from (p_new - p_allowed) $$;

-- ¿Sigue abierta la ventana de 48 h para editar la evaluación (desde el fin de la práctica)?
create or replace function public.evaluation_window_open(p_evaluation_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce((select now() <= l.ends_at + interval '48 hours'
                   from public.lesson_evaluations e join public.lessons l on l.id = e.lesson_id
                   where e.id = p_evaluation_id), false)
$$;

revoke all on function public._changed_outside(jsonb, jsonb, text[]) from public, anon, authenticated;
grant execute on function public._changed_outside(jsonb, jsonb, text[]) to authenticated, service_role;
revoke all on function public.evaluation_window_open(uuid) from public, anon, authenticated;
grant execute on function public.evaluation_window_open(uuid) to authenticated, service_role;

-- ============================================================
-- 4. Políticas
-- Notación: staff = director|secretaria. Se usan subselects (initPlan) para cachear los helpers.
-- ============================================================

-- ENT-SCH: staff lee la fila; solo director actualiza. Profesor/alumno: vista v_school_public.
create policy schools_select_staff on public.schools for select to authenticated
  using ((select public.is_staff()));
create policy schools_update_director on public.schools for update to authenticated
  using ((select public.is_director())) with check ((select public.is_director()));

-- ENT-USR
create policy profiles_select_own on public.profiles for select to authenticated
  using (id = (select auth.uid()) and (select public.current_app_role()) is not null);
create policy profiles_select_staff on public.profiles for select to authenticated
  using ((select public.is_staff()));
create policy profiles_insert on public.profiles for insert to authenticated
  with check ((select public.is_director())
              or ((select public.is_secretaria()) and role in ('alumno', 'profesor')));
create policy profiles_update on public.profiles for update to authenticated
  using ((select public.is_director()) or id = (select auth.uid()))
  with check ((select public.is_director()) or id = (select auth.uid()));

-- ENT-SET
create policy school_settings_select_staff on public.school_settings for select to authenticated
  using ((select public.is_staff()));
create policy school_settings_update_director on public.school_settings for update to authenticated
  using ((select public.is_director())) with check ((select public.is_director()));

-- ENT-PRC
create policy price_items_select_staff on public.price_items for select to authenticated
  using ((select public.is_staff()));
create policy price_items_select_alumno on public.price_items for select to authenticated
  using ((select public.current_app_role()) = 'alumno' and is_active and deleted_at is null);
create policy price_items_insert_director on public.price_items for insert to authenticated
  with check ((select public.is_director()));
create policy price_items_update_director on public.price_items for update to authenticated
  using ((select public.is_director())) with check ((select public.is_director()));

-- ENT-TPL (secretaría solo actualiza body: guard)
create policy message_templates_select_staff on public.message_templates for select to authenticated
  using ((select public.is_staff()));
create policy message_templates_insert_director on public.message_templates for insert to authenticated
  with check ((select public.is_director()));
create policy message_templates_update_staff on public.message_templates for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-STU
create policy students_select_staff on public.students for select to authenticated
  using ((select public.is_staff()));
create policy students_select_profesor on public.students for select to authenticated
  using ((select public.current_app_role()) = 'profesor' and deleted_at is null
         and (select public.instructor_has_student(id)));
create policy students_select_alumno on public.students for select to authenticated
  using (deleted_at is null and id = (select public.current_student_id()));
create policy students_insert_staff on public.students for insert to authenticated
  with check ((select public.is_staff()));
create policy students_update_staff on public.students for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy students_update_alumno on public.students for update to authenticated
  using (deleted_at is null and id = (select public.current_student_id()))
  with check (id = (select public.current_student_id()));

-- ENT-LEA
create policy leads_select_staff on public.leads for select to authenticated using ((select public.is_staff()));
create policy leads_insert_staff on public.leads for insert to authenticated with check ((select public.is_staff()));
create policy leads_update_staff on public.leads for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-INS (alumno/profesor ajeno: vista v_instructors_public)
create policy instructors_select_staff on public.instructors for select to authenticated
  using ((select public.is_staff()));
create policy instructors_select_own on public.instructors for select to authenticated
  using (deleted_at is null and id = (select public.current_instructor_id()));
create policy instructors_insert_staff on public.instructors for insert to authenticated
  with check ((select public.is_staff()));
create policy instructors_update_staff on public.instructors for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy instructors_update_own on public.instructors for update to authenticated
  using (deleted_at is null and id = (select public.current_instructor_id()))
  with check (id = (select public.current_instructor_id()));

-- ENT-VEH (alumno: vista v_vehicles_public)
create policy vehicles_select_staff on public.vehicles for select to authenticated
  using ((select public.is_staff()));
create policy vehicles_select_profesor on public.vehicles for select to authenticated
  using ((select public.current_app_role()) = 'profesor' and deleted_at is null);
create policy vehicles_insert_staff on public.vehicles for insert to authenticated
  with check ((select public.is_staff()));
create policy vehicles_update_staff on public.vehicles for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-VIN
create policy vehicle_incidents_select_staff on public.vehicle_incidents for select to authenticated
  using ((select public.is_staff()));
create policy vehicle_incidents_select_own on public.vehicle_incidents for select to authenticated
  using (deleted_at is null and reported_by_profile_id = (select auth.uid())
         and (select public.current_app_role()) = 'profesor');
create policy vehicle_incidents_insert_staff on public.vehicle_incidents for insert to authenticated
  with check ((select public.is_staff()));
create policy vehicle_incidents_insert_profesor on public.vehicle_incidents for insert to authenticated
  with check ((select public.current_app_role()) = 'profesor' and reported_by_profile_id = (select auth.uid()));
create policy vehicle_incidents_update_staff on public.vehicle_incidents for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-AVA (el profesor ve también sus filas borradas: soft delete con RETURNING)
create policy availability_select_staff on public.instructor_availability for select to authenticated
  using ((select public.is_staff()));
create policy availability_select_own on public.instructor_availability for select to authenticated
  using (instructor_id = (select public.current_instructor_id()));
create policy availability_insert_staff on public.instructor_availability for insert to authenticated
  with check ((select public.is_staff()));
create policy availability_insert_own on public.instructor_availability for insert to authenticated
  with check (instructor_id = (select public.current_instructor_id()));
create policy availability_update_staff on public.instructor_availability for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy availability_update_own on public.instructor_availability for update to authenticated
  using (instructor_id = (select public.current_instructor_id()))
  with check (instructor_id = (select public.current_instructor_id()));

-- ENT-LES: el alumno NO tiene políticas de escritura (usa book_lesson/cancel_lesson).
create policy lessons_select_staff on public.lessons for select to authenticated
  using ((select public.is_staff()));
create policy lessons_select_profesor on public.lessons for select to authenticated
  using (deleted_at is null and instructor_id = (select public.current_instructor_id()));
create policy lessons_select_alumno on public.lessons for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy lessons_insert_staff on public.lessons for insert to authenticated
  with check ((select public.is_staff()));
create policy lessons_update_staff on public.lessons for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy lessons_update_profesor on public.lessons for update to authenticated
  using (deleted_at is null and instructor_id = (select public.current_instructor_id()))
  with check (instructor_id = (select public.current_instructor_id()));

-- ENT-WAI
create policy waitlist_entries_select_staff on public.waitlist_entries for select to authenticated
  using ((select public.is_staff()));
create policy waitlist_entries_select_alumno on public.waitlist_entries for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy waitlist_entries_insert_staff on public.waitlist_entries for insert to authenticated
  with check ((select public.is_staff()));
create policy waitlist_entries_insert_alumno on public.waitlist_entries for insert to authenticated
  with check (student_id = (select public.current_student_id()));
create policy waitlist_entries_update_staff on public.waitlist_entries for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy waitlist_entries_update_alumno on public.waitlist_entries for update to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()))
  with check (student_id = (select public.current_student_id()));

-- ENT-WOF
create policy waitlist_offers_select_staff on public.waitlist_offers for select to authenticated
  using ((select public.is_staff()));
create policy waitlist_offers_insert_staff on public.waitlist_offers for insert to authenticated
  with check ((select public.is_staff()));
create policy waitlist_offers_update_staff on public.waitlist_offers for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-WOR: solo lectura; escrituras vía funciones (token). La subconsulta a waitlist_entries
-- hereda su RLS (el alumno solo ve sus entradas).
create policy waitlist_recipients_select_staff on public.waitlist_offer_recipients for select to authenticated
  using ((select public.is_staff()));
create policy waitlist_recipients_select_alumno on public.waitlist_offer_recipients for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'alumno'
         and exists (select 1 from public.waitlist_entries e where e.id = entry_id));

-- ENT-EVA: director CRUD; secretaría solo lectura; profesor C/R/U own (48 h: guard); alumno R own.
create policy lesson_evaluations_select_staff on public.lesson_evaluations for select to authenticated
  using ((select public.is_staff()));
create policy lesson_evaluations_select_profesor on public.lesson_evaluations for select to authenticated
  using (deleted_at is null and instructor_id = (select public.current_instructor_id()));
create policy lesson_evaluations_select_alumno on public.lesson_evaluations for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy lesson_evaluations_insert_director on public.lesson_evaluations for insert to authenticated
  with check ((select public.is_director()));
create policy lesson_evaluations_insert_profesor on public.lesson_evaluations for insert to authenticated
  with check (instructor_id = (select public.current_instructor_id()));
create policy lesson_evaluations_update_director on public.lesson_evaluations for update to authenticated
  using ((select public.is_director())) with check ((select public.is_director()));
create policy lesson_evaluations_update_profesor on public.lesson_evaluations for update to authenticated
  using (deleted_at is null and instructor_id = (select public.current_instructor_id()))
  with check (instructor_id = (select public.current_instructor_id()));

-- ENT-EVI: hereda visibilidad de la evaluación (la subconsulta aplica RLS de lesson_evaluations).
create policy evaluation_items_select on public.lesson_evaluation_items for select to authenticated
  using (exists (select 1 from public.lesson_evaluations e where e.id = evaluation_id)
         and (deleted_at is null or (select public.current_app_role()) in ('director', 'secretaria', 'profesor')));
create policy evaluation_items_insert on public.lesson_evaluation_items for insert to authenticated
  with check ((select public.is_director())
              or ((select public.current_app_role()) = 'profesor'
                  and exists (select 1 from public.lesson_evaluations e
                              where e.id = evaluation_id and e.instructor_id = (select public.current_instructor_id()))));
create policy evaluation_items_update on public.lesson_evaluation_items for update to authenticated
  using ((select public.is_director())
         or ((select public.current_app_role()) = 'profesor'
             and exists (select 1 from public.lesson_evaluations e
                         where e.id = evaluation_id and e.instructor_id = (select public.current_instructor_id()))))
  with check ((select public.is_director())
              or ((select public.current_app_role()) = 'profesor'
                  and exists (select 1 from public.lesson_evaluations e
                              where e.id = evaluation_id and e.instructor_id = (select public.current_instructor_id()))));

-- ENT-PCK
create policy lesson_packs_select_staff on public.lesson_packs for select to authenticated
  using ((select public.is_staff()));
create policy lesson_packs_select_profesor on public.lesson_packs for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'profesor'
         and (select public.instructor_has_student(student_id)));
create policy lesson_packs_select_alumno on public.lesson_packs for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy lesson_packs_insert_staff on public.lesson_packs for insert to authenticated
  with check ((select public.is_staff()));
create policy lesson_packs_update_staff on public.lesson_packs for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-CHG
create policy charges_select_staff on public.charges for select to authenticated
  using ((select public.is_staff()));
create policy charges_select_alumno on public.charges for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy charges_insert_staff on public.charges for insert to authenticated
  with check ((select public.is_staff()));
create policy charges_update_staff on public.charges for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-PAY: secretaría C y U/D solo el mismo día (día local de la autoescuela, por created_at).
create policy payments_select_staff on public.payments for select to authenticated
  using ((select public.is_staff()));
create policy payments_select_alumno on public.payments for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy payments_insert_staff on public.payments for insert to authenticated
  with check ((select public.is_staff()) and registered_by_profile_id = (select auth.uid()));
create policy payments_update_director on public.payments for update to authenticated
  using ((select public.is_director())) with check ((select public.is_director()));
create policy payments_update_secretaria on public.payments for update to authenticated
  using ((select public.is_secretaria()) and (select public.same_school_day(created_at)))
  with check ((select public.is_secretaria()));

-- ENT-DOC
create policy documents_select_staff on public.documents for select to authenticated
  using ((select public.is_staff()));
create policy documents_select_alumno on public.documents for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy documents_insert_staff on public.documents for insert to authenticated
  with check ((select public.is_staff()));
create policy documents_insert_alumno on public.documents for insert to authenticated
  with check (student_id = (select public.current_student_id()));
create policy documents_update_staff on public.documents for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));
create policy documents_update_alumno on public.documents for update to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()) and status in ('missing', 'rejected'))
  with check (student_id = (select public.current_student_id()));

-- ENT-THA / ENT-THR
create policy theory_access_select_staff on public.theory_access for select to authenticated
  using ((select public.is_staff()));
create policy theory_access_select_profesor on public.theory_access for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'profesor'
         and (select public.instructor_has_student(student_id)));
create policy theory_access_select_alumno on public.theory_access for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy theory_access_insert_staff on public.theory_access for insert to authenticated
  with check ((select public.is_staff()));
create policy theory_access_update_staff on public.theory_access for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

create policy theory_results_select_staff on public.theory_results for select to authenticated
  using ((select public.is_staff()));
create policy theory_results_select_profesor on public.theory_results for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'profesor'
         and (select public.instructor_has_student(student_id)));
create policy theory_results_select_alumno on public.theory_results for select to authenticated
  using (deleted_at is null and student_id = (select public.current_student_id()));
create policy theory_results_insert_staff on public.theory_results for insert to authenticated
  with check ((select public.is_staff()));
create policy theory_results_update_staff on public.theory_results for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-EXA (el alumno no tiene acceso: decisión de producto)
create policy exams_select_staff on public.exams for select to authenticated using ((select public.is_staff()));
create policy exams_select_profesor on public.exams for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'profesor'
         and (select public.instructor_has_student(student_id)));
create policy exams_insert_staff on public.exams for insert to authenticated with check ((select public.is_staff()));
create policy exams_update_staff on public.exams for update to authenticated
  using ((select public.is_staff())) with check ((select public.is_staff()));

-- ENT-MSG
create policy messages_select_staff on public.messages for select to authenticated
  using ((select public.is_staff()));
create policy messages_select_profesor on public.messages for select to authenticated
  using (deleted_at is null and (select public.current_app_role()) = 'profesor' and channel = 'internal'
         and (recipient_profile_id = (select auth.uid()) or sent_by_profile_id = (select auth.uid())));
create policy messages_select_alumno on public.messages for select to authenticated
  using (deleted_at is null and recipient_student_id = (select public.current_student_id()));
create policy messages_insert_staff on public.messages for insert to authenticated
  with check ((select public.is_staff()));
create policy messages_insert_profesor on public.messages for insert to authenticated
  with check ((select public.current_app_role()) = 'profesor' and channel = 'internal'
              and direction = 'outbound' and sent_by_profile_id = (select auth.uid()));

-- ENT-AUD: solo el director lee; nadie escribe (triggers SECURITY DEFINER insertan).
create policy audit_log_select_director on public.audit_log for select to authenticated
  using ((select public.is_director()));

-- ============================================================
-- 5. Triggers GUARD (BEFORE; solo restringen a usuarios finales, ver is_end_user())
-- ============================================================

-- Soft delete: 'director' = solo el director cambia deleted_at; 'none' = nadie (tablas singleton).
create or replace function public.guard_deleted_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() then return new; end if;
  if new.deleted_at is distinct from old.deleted_at then
    if tg_argv[0] = 'none' or not public.is_director() then
      raise exception 'No tienes permiso para borrar/restaurar este registro' using errcode = 'CL403', hint = 'delete_not_allowed';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.guard_profiles()
returns trigger language plpgsql set search_path = ''
as $$
declare v_role public.app_role;
begin
  if not public.is_end_user() then return new; end if;
  v_role := public.current_app_role();
  if tg_op = 'INSERT' then
    if v_role = 'secretaria' and new.role not in ('alumno', 'profesor') then
      raise exception 'Secretaría solo puede crear usuarios alumno o profesor' using errcode = 'CL403', hint = 'role_not_assignable';
    end if;
    return new;
  end if;
  if v_role = 'director' then
    if new.id = auth.uid() and new.role is distinct from old.role then
      raise exception 'No puedes cambiar tu propio rol' using errcode = 'CL403', hint = 'own_role_change';
    end if;
    if new.id = auth.uid() and old.is_active and not new.is_active then
      raise exception 'No puedes desactivarte a ti mismo' using errcode = 'CL403', hint = 'self_deactivation';
    end if;
    return new;
  end if;
  if public._changed_outside(to_jsonb(old), to_jsonb(new), array['full_name', 'phone', 'updated_at']) then
    raise exception 'Solo puedes editar tu nombre y teléfono' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  return new;
end;
$$;

create or replace function public.guard_students()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() then return new; end if;
  if public.current_app_role() = 'alumno'
     and public._changed_outside(to_jsonb(old), to_jsonb(new),
         array['phone', 'email', 'address', 'city', 'postal_code', 'whatsapp_opt_in', 'updated_at']) then
    raise exception 'El alumno solo puede editar sus datos de contacto' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  return new;
end;
$$;

create or replace function public.guard_instructors()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() then return new; end if;
  if public.current_app_role() = 'profesor'
     and public._changed_outside(to_jsonb(old), to_jsonb(new), array['phone', 'color', 'updated_at']) then
    raise exception 'El profesor solo puede editar su teléfono y color' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  return new;
end;
$$;

create or replace function public.guard_message_templates()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() then return new; end if;
  if public.is_secretaria() and public._changed_outside(to_jsonb(old), to_jsonb(new), array['body', 'updated_at']) then
    raise exception 'Secretaría solo puede editar el texto (body) de la plantilla' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  return new;
end;
$$;

create or replace function public.guard_lessons()
returns trigger language plpgsql set search_path = ''
as $$
declare v_role public.app_role;
begin
  if not public.is_end_user() then return new; end if;
  v_role := public.current_app_role();
  if tg_op = 'INSERT' then
    if new.status <> 'scheduled' or new.consumes_credit is not null or new.cancelled_at is not null
       or new.cancelled_by_profile_id is not null then
      raise exception 'Una práctica nueva debe crearse scheduled y sin datos de cierre' using errcode = 'CL422', hint = 'invalid_new_lesson';
    end if;
    if v_role in ('director', 'secretaria') and new.booking_source::text <> v_role::text then
      raise exception 'booking_source debe coincidir con tu rol' using errcode = 'CL403', hint = 'invalid_booking_source';
    end if;
    new.booked_by_profile_id := auth.uid();
    return new;
  end if;
  if new.consumes_credit is distinct from old.consumes_credit then
    raise exception 'consumes_credit lo calcula el sistema al cerrar la práctica' using errcode = 'CL403', hint = 'consumes_credit_readonly';
  end if;
  if new.booking_source is distinct from old.booking_source
     or new.booked_by_profile_id is distinct from old.booked_by_profile_id then
    raise exception 'El origen de la reserva es inmutable' using errcode = 'CL403', hint = 'booking_source_readonly';
  end if;
  if v_role = 'profesor' then
    if public._changed_outside(to_jsonb(old), to_jsonb(new), array['status', 'late_minutes', 'updated_at']) then
      raise exception 'El profesor solo puede modificar status y late_minutes' using errcode = 'CL403', hint = 'column_not_editable';
    end if;
    if now() > old.ends_at + interval '48 hours' then
      raise exception 'Han pasado más de 48 h: solo secretaría/director pueden modificar la práctica' using errcode = 'CL403', hint = 'close_window_expired';
    end if;
    if new.status is distinct from old.status then
      if old.status <> 'scheduled' or new.status not in ('completed', 'no_show') then
        raise exception 'El profesor solo puede cerrar una práctica scheduled como completed o no_show' using errcode = 'CL403', hint = 'invalid_status';
      end if;
      if now() < old.starts_at then
        raise exception 'La práctica aún no ha empezado' using errcode = 'CL422', hint = 'lesson_not_started';
      end if;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.guard_waitlist_entries()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() or public.current_app_role() <> 'alumno' then return new; end if;
  if tg_op = 'INSERT' then
    if new.status <> 'waiting' or new.resulting_lesson_id is not null then
      raise exception 'La entrada debe crearse en estado waiting' using errcode = 'CL422', hint = 'invalid_new_entry';
    end if;
    return new;
  end if;
  if public._changed_outside(to_jsonb(old), to_jsonb(new),
       array['status', 'preferred_instructor_id', 'preferred_weekdays', 'preferred_time_ranges',
             'earliest_date', 'latest_date', 'updated_at']) then
    raise exception 'El alumno solo puede cambiar sus preferencias o cancelar' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  if new.status is distinct from old.status and not (old.status in ('waiting', 'offered') and new.status = 'cancelled') then
    raise exception 'El alumno solo puede cancelar su entrada' using errcode = 'CL403', hint = 'invalid_status';
  end if;
  return new;
end;
$$;

create or replace function public.guard_documents()
returns trigger language plpgsql set search_path = ''
as $$
declare v_role public.app_role;
begin
  if not public.is_end_user() then return new; end if;
  v_role := public.current_app_role();
  if v_role = 'alumno' then
    if tg_op = 'UPDATE' and public._changed_outside(to_jsonb(old), to_jsonb(new),
         array['file_path', 'status', 'uploaded_by_profile_id', 'updated_at']) then
      raise exception 'El alumno solo puede subir el archivo del documento' using errcode = 'CL403', hint = 'column_not_editable';
    end if;
    if new.status <> 'uploaded' or new.file_path is null then
      raise exception 'El alumno solo puede dejar el documento en estado uploaded con archivo' using errcode = 'CL403', hint = 'invalid_status';
    end if;
    new.uploaded_by_profile_id := auth.uid();
    if tg_op = 'INSERT' then
      new.reviewed_by_profile_id := null; new.reviewed_at := null; new.rejection_reason := null;
    end if;
    return new;
  end if;
  if tg_op = 'UPDATE' and new.status is distinct from old.status and new.status in ('approved', 'rejected') then
    if new.status = 'rejected' and coalesce(btrim(new.rejection_reason), '') = '' then
      raise exception 'Rechazar un documento exige rejection_reason' using errcode = 'CL422', hint = 'rejection_reason_required';
    end if;
    new.reviewed_by_profile_id := auth.uid();
    new.reviewed_at := now();
  end if;
  return new;
end;
$$;

create or replace function public.guard_payments()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() then return new; end if;
  if tg_op = 'INSERT' then
    new.registered_by_profile_id := auth.uid();
    new.receipt_number := null;   -- lo asigna trg_15_receipt
    return new;
  end if;
  if new.receipt_number is distinct from old.receipt_number
     or new.registered_by_profile_id is distinct from old.registered_by_profile_id
     or (new.student_id is distinct from old.student_id and not public.is_director()) then
    raise exception 'Número de recibo, autor y alumno del pago no son editables' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  return new;
end;
$$;

create or replace function public.guard_lesson_evaluations()
returns trigger language plpgsql set search_path = ''
as $$
declare v_end timestamptz;
begin
  if not public.is_end_user() or public.current_app_role() is distinct from 'profesor' then return new; end if;
  if tg_op = 'UPDATE' and (new.lesson_id is distinct from old.lesson_id
       or new.instructor_id is distinct from old.instructor_id or new.student_id is distinct from old.student_id) then
    raise exception 'lesson_id, instructor_id y student_id de la evaluación son inmutables' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  select l.ends_at into v_end from public.lessons l where l.id = new.lesson_id;  -- RLS: solo sus prácticas
  if v_end is null then
    raise exception 'Práctica no encontrada' using errcode = 'CL404', hint = 'not_found';
  end if;
  if now() > v_end + interval '48 hours' then
    raise exception 'Han pasado más de 48 h desde la práctica' using errcode = 'CL403', hint = 'evaluation_window_closed';
  end if;
  return new;
end;
$$;

create or replace function public.guard_lesson_evaluation_items()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not public.is_end_user() or public.current_app_role() is distinct from 'profesor' then return new; end if;
  if tg_op = 'UPDATE' and new.evaluation_id is distinct from old.evaluation_id then
    raise exception 'evaluation_id es inmutable' using errcode = 'CL403', hint = 'column_not_editable';
  end if;
  if not public.evaluation_window_open(new.evaluation_id) then
    raise exception 'Han pasado más de 48 h desde la práctica' using errcode = 'CL403', hint = 'evaluation_window_closed';
  end if;
  return new;
end;
$$;

-- audit_log: inmutable incluso para el propietario.
create or replace function public.audit_log_immutable()
returns trigger language plpgsql set search_path = ''
as $$
begin
  raise exception 'audit_log es de solo inserción' using errcode = 'CL403', hint = 'audit_immutable';
end;
$$;

do $$
declare f text;
begin
  foreach f in array array['guard_deleted_at','guard_profiles','guard_students','guard_instructors',
    'guard_message_templates','guard_lessons','guard_waitlist_entries','guard_documents','guard_payments',
    'guard_lesson_evaluations','guard_lesson_evaluation_items','audit_log_immutable']
  loop
    execute format('revoke all on function public.%I() from public, anon, authenticated', f);
  end loop;
end $$;

create trigger trg_10_guard before insert or update on public.profiles
  for each row execute function public.guard_profiles();
create trigger trg_10_guard before update on public.students
  for each row execute function public.guard_students();
create trigger trg_10_guard before update on public.instructors
  for each row execute function public.guard_instructors();
create trigger trg_10_guard before update on public.message_templates
  for each row execute function public.guard_message_templates();
create trigger trg_10_guard before insert or update on public.lessons
  for each row execute function public.guard_lessons();
create trigger trg_10_guard before insert or update on public.waitlist_entries
  for each row execute function public.guard_waitlist_entries();
create trigger trg_10_guard before insert or update on public.documents
  for each row execute function public.guard_documents();
create trigger trg_10_guard before insert or update on public.payments
  for each row execute function public.guard_payments();
create trigger trg_10_guard before insert or update on public.lesson_evaluations
  for each row execute function public.guard_lesson_evaluations();
create trigger trg_10_guard before insert or update on public.lesson_evaluation_items
  for each row execute function public.guard_lesson_evaluation_items();

-- Soft delete solo director (tablas donde secretaría tiene CRU sin D, y similares).
create trigger trg_11_guard_deleted before update on public.instructors
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.vehicles
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.vehicle_incidents
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.theory_access
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.theory_results
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.lesson_evaluations
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.message_templates
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.profiles
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.price_items
  for each row execute function public.guard_deleted_at('director');
create trigger trg_11_guard_deleted before update on public.schools
  for each row execute function public.guard_deleted_at('none');
create trigger trg_11_guard_deleted before update on public.school_settings
  for each row execute function public.guard_deleted_at('none');

create trigger trg_00_audit_immutable before update or delete on public.audit_log
  for each row execute function public.audit_log_immutable();
create trigger trg_01_audit_no_truncate before truncate on public.audit_log
  for each statement execute function public.audit_log_immutable();

-- ============================================================
-- 6. Vistas: campos públicos y columnas ocultas (propietario: no son security_invoker;
--    filtran a mano con los helpers; ver docs/database/README.md).
-- ============================================================
create view public.v_school_public as
select s.id, s.name, s.address, s.city, s.postal_code, s.province, s.phone, s.email, s.timezone, s.logo_path
from public.schools s
where s.deleted_at is null and public.current_app_role() is not null;

create view public.v_school_settings_public as
select t.default_lesson_minutes, t.cancellation_notice_hours, t.no_show_consumes_credit,
       t.late_cancellation_consumes_credit, t.max_active_bookings_per_student, t.booking_window_days,
       t.student_self_booking_enabled, t.business_hours, t.theory_platform_name, t.theory_platform_url
from public.school_settings t
where t.deleted_at is null and public.current_app_role() is not null;

create view public.v_instructors_public as
select i.id, i.first_name, i.last_name
from public.instructors i
where i.deleted_at is null and i.is_active and public.current_app_role() is not null;

create view public.v_vehicles_public as
select v.id, v.brand, v.model, v.transmission
from public.vehicles v
where v.deleted_at is null and public.current_app_role() is not null;

create view public.v_students_full as
select s.* from public.students s
where public.is_staff();

create view public.v_lesson_evaluations_internal as
select e.* from public.lesson_evaluations e
where e.deleted_at is null
  and (public.is_staff() or (public.current_app_role() = 'profesor' and e.instructor_id = public.current_instructor_id()));

comment on view public.v_school_public is 'ENT-SCH R pub: campos públicos para profesor/alumno (y staff).';
comment on view public.v_school_settings_public is 'ENT-SET R pub: reglas visibles para todos los roles.';
comment on view public.v_instructors_public is 'ENT-INS R pub (nombre).';
comment on view public.v_vehicles_public is 'ENT-VEH R pub (marca, modelo, transmisión).';
comment on view public.v_students_full is 'Solo staff: students con notes (columna oculta en la tabla).';
comment on view public.v_lesson_evaluations_internal is 'Staff y profesor autor: lesson_evaluations con internal_notes.';

revoke all on public.v_school_public, public.v_school_settings_public, public.v_instructors_public,
  public.v_vehicles_public, public.v_students_full, public.v_lesson_evaluations_internal from anon, authenticated;
grant select on public.v_school_public, public.v_school_settings_public, public.v_instructors_public,
  public.v_vehicles_public, public.v_students_full, public.v_lesson_evaluations_internal
  to authenticated, service_role;
