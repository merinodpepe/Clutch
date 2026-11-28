-- 20261128001500_rls.sql — grants + Row Level Security. Implementa core/permissions.md.
-- Aquí NO hay aislamiento entre autoescuelas (cada una tiene su BD): RLS separa ROLES y ÁMBITOS (all/own/rel).
--
-- Reglas del diseño:
--  1. Sin política = sin acceso. anon no tiene acceso a nada.
--  2. authenticated NO puede borrar filas (D = borrado lógico vía UPDATE deleted_at). Solo service_role borra físicamente.
--  3. Donde un rol ve solo ALGUNAS columnas (notas internas, token_hash), accede por vista (v_*) o función,
--     nunca por la tabla.
--  4. Las políticas de SELECT del staff no filtran deleted_at (para poder restaurar y porque un UPDATE de
--     borrado lógico fallaría si el SELECT lo ocultara). Los clientes filtran `deleted_at is null`.
--     Los roles que no pueden borrar (alumno, profesor) sí ven filtrado.
--  5. Toda tabla nueva DEBE habilitar RLS y tener sus grants aquí o en su migración (lo comprueba un test).

-- ---------- Grants ----------
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon;
revoke all on all functions in schema app    from public, anon;

grant select, insert, update on all tables in schema public to authenticated;
revoke insert, update on public.audit_log from authenticated;                   -- solo lectura (secretaría)
revoke all on public.waitlist_offer_recipients from authenticated;              -- sin token_hash
grant select (id, offer_id, entry_id, message_id, status, responded_at, created_at, updated_at, deleted_at)
  on public.waitlist_offer_recipients to authenticated;
grant all on all tables    in schema public to service_role;
grant all on all sequences in schema public to service_role;
grant usage on sequence public.payments_receipt_seq to authenticated;

-- Del esquema app solo se exponen a `authenticated` los predicados que usan las políticas RLS y las vistas.
-- La lógica interna (create_lesson, instructor_free_ranges, triggers…) NO es ejecutable por clientes
-- aunque algún día se añadiera `app` a los esquemas expuestos de la API.
grant execute on all functions in schema app to service_role;
grant execute on function
  app.jwt_claim(text), app.is_service(), app.actor_kind(), app.my_role(), app.is_staff(), app.my_secretary_id(),
  app.is_profesor(), app.is_alumno(), app.my_student_id(), app.my_instructor_id(),
  app.instructor_has_student(uuid), app.can_read_student(uuid), app.school_tz(), app.school_today(),
  app.evaluation_is_mine(uuid), app.evaluation_is_editable_by_me(uuid), app.evaluation_is_by_me(uuid)
to authenticated;
grant execute on function
  public.get_available_slots(timestamptz, timestamptz, uuid, uuid),
  public.book_lesson(uuid, uuid, timestamptz, uuid, text),
  public.cancel_lesson(uuid, text),
  public.close_lesson(uuid, public.lesson_status, integer),
  public.create_waitlist_offer_recipient(uuid, uuid),
  public.accept_waitlist_offer(text),
  public.expire_waitlist_offers(),
  public.update_my_contact(text, text, text, text, text),
  public.update_my_instructor_profile(text, text)
to authenticated, service_role;

-- ---------- Habilitar RLS en TODAS las tablas ----------
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- ---------- ENT-SCH school_profile · ENT-SET school_settings (R y U secretaría; resto por v_school_*) ----------
create policy school_profile_select  on public.school_profile  for select to authenticated using (app.is_staff());
create policy school_profile_insert  on public.school_profile  for insert to authenticated with check (app.is_staff());
create policy school_profile_update  on public.school_profile  for update to authenticated using (app.is_staff()) with check (app.is_staff());
create policy school_settings_select on public.school_settings for select to authenticated using (app.is_staff());
create policy school_settings_update on public.school_settings for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-USR profiles ----------
create policy profiles_select on public.profiles for select to authenticated
  using (app.is_staff() or id = auth.uid());
create policy profiles_insert on public.profiles for insert to authenticated
  with check (app.is_staff() and role in ('alumno','profesor'));    -- las secretarias las da de alta el backend
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid() or (app.is_staff() and role <> 'secretaria'))
  with check (id = auth.uid() or (app.is_staff() and role <> 'secretaria'));

-- ---------- ENT-SEC secretaries (altas y bajas: backend; la secretaría ve a su equipo y edita su propia ficha)
create policy secretaries_select on public.secretaries for select to authenticated using (app.is_staff());
create policy secretaries_update on public.secretaries for update to authenticated
  using (profile_id = auth.uid() and app.is_staff()) with check (profile_id = auth.uid() and app.is_staff());

-- ---------- ENT-PRC price_items ----------
create policy price_items_select on public.price_items for select to authenticated
  using (app.is_staff() or (app.is_alumno() and is_active and deleted_at is null));
create policy price_items_insert on public.price_items for insert to authenticated with check (app.is_staff());
create policy price_items_update on public.price_items for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-TPL message_templates ----------
create policy message_templates_select on public.message_templates for select to authenticated using (app.is_staff());
create policy message_templates_insert on public.message_templates for insert to authenticated with check (app.is_staff());
create policy message_templates_update on public.message_templates for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-STU students · ENT-LEA leads (solo staff; el resto por v_my_student / v_instructor_students) ----------
create policy students_all_select on public.students for select to authenticated using (app.is_staff());
create policy students_all_insert on public.students for insert to authenticated with check (app.is_staff());
create policy students_all_update on public.students for update to authenticated using (app.is_staff()) with check (app.is_staff());
create policy leads_select on public.leads for select to authenticated using (app.is_staff());
create policy leads_insert on public.leads for insert to authenticated with check (app.is_staff());
create policy leads_update on public.leads for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-INS instructors · ENT-VEH vehicles · ENT-VIN vehicle_incidents ----------
create policy instructors_select on public.instructors for select to authenticated
  using (app.is_staff() or (profile_id = auth.uid() and deleted_at is null and app.is_profesor()));
create policy instructors_insert on public.instructors for insert to authenticated with check (app.is_staff());
create policy instructors_update on public.instructors for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy vehicles_select on public.vehicles for select to authenticated
  using (app.is_staff() or (app.is_profesor() and deleted_at is null));
create policy vehicles_insert on public.vehicles for insert to authenticated with check (app.is_staff());
create policy vehicles_update on public.vehicles for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy vehicle_incidents_select on public.vehicle_incidents for select to authenticated
  using (app.is_staff() or (app.is_profesor() and reported_by_profile_id = auth.uid() and deleted_at is null));
create policy vehicle_incidents_insert on public.vehicle_incidents for insert to authenticated
  with check (app.is_staff() or (app.is_profesor() and reported_by_profile_id = auth.uid()));
create policy vehicle_incidents_update on public.vehicle_incidents for update to authenticated
  using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-AVA instructor_availability (staff all; profesor CRUD own; el alumno usa get_available_slots) ----------
create policy availability_select on public.instructor_availability for select to authenticated
  using (app.is_staff() or instructor_id = app.my_instructor_id());
create policy availability_insert on public.instructor_availability for insert to authenticated
  with check (app.is_staff() or instructor_id = app.my_instructor_id());
create policy availability_update on public.instructor_availability for update to authenticated
  using (app.is_staff() or instructor_id = app.my_instructor_id())
  with check (app.is_staff() or instructor_id = app.my_instructor_id());

-- ---------- ENT-LES lessons (escritura de profesor/alumno solo vía book_lesson / cancel_lesson / close_lesson) ----------
create policy lessons_select on public.lessons for select to authenticated
  using (app.is_staff()
         or (deleted_at is null and (instructor_id = app.my_instructor_id() or student_id = app.my_student_id())));
create policy lessons_insert on public.lessons for insert to authenticated with check (app.is_staff());
create policy lessons_update on public.lessons for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-WAI / WOF / WOR lista de espera ----------
create policy waitlist_entries_select on public.waitlist_entries for select to authenticated
  using (app.is_staff() or (student_id = app.my_student_id() and deleted_at is null));
create policy waitlist_entries_insert on public.waitlist_entries for insert to authenticated
  with check (app.is_staff() or (student_id = app.my_student_id() and status = 'waiting' and resulting_lesson_id is null));
create policy waitlist_entries_update on public.waitlist_entries for update to authenticated
  using (app.is_staff() or student_id = app.my_student_id())
  with check (app.is_staff() or student_id = app.my_student_id());
create policy waitlist_offers_select on public.waitlist_offers for select to authenticated using (app.is_staff());
create policy waitlist_offers_insert on public.waitlist_offers for insert to authenticated with check (app.is_staff());
create policy waitlist_offers_update on public.waitlist_offers for update to authenticated using (app.is_staff()) with check (app.is_staff());
create policy waitlist_recipients_select on public.waitlist_offer_recipients for select to authenticated using (app.is_staff());
-- (insert/update de destinatarios: solo funciones del backend; el alumno ve v_my_waitlist_offers)

-- ---------- ENT-EVA / EVI evaluaciones ----------
create policy evaluations_select on public.lesson_evaluations for select to authenticated
  using (app.is_staff() or (instructor_id = app.my_instructor_id() and deleted_at is null));
create policy evaluations_insert on public.lesson_evaluations for insert to authenticated
  with check (instructor_id = app.my_instructor_id());
create policy evaluations_update on public.lesson_evaluations for update to authenticated
  using (instructor_id = app.my_instructor_id()
         and exists (select 1 from public.lessons l where l.id = lesson_id and l.ends_at + interval '48 hours' > now()))
  with check (instructor_id = app.my_instructor_id());

create policy evaluation_items_select on public.lesson_evaluation_items for select to authenticated
  using (app.is_staff() or app.evaluation_is_mine(evaluation_id));
create policy evaluation_items_insert on public.lesson_evaluation_items for insert to authenticated
  with check (app.evaluation_is_by_me(evaluation_id));
create policy evaluation_items_update on public.lesson_evaluation_items for update to authenticated
  using (app.evaluation_is_editable_by_me(evaluation_id))
  with check (app.evaluation_is_by_me(evaluation_id));

-- ---------- ENT-PCK / CHG / PAY pagos ----------
create policy packs_select on public.lesson_packs for select to authenticated
  using (app.is_staff() or (deleted_at is null and (student_id = app.my_student_id()
         or (app.is_profesor() and app.instructor_has_student(student_id)))));
create policy packs_insert on public.lesson_packs for insert to authenticated with check (app.is_staff());
create policy packs_update on public.lesson_packs for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy charges_select on public.charges for select to authenticated
  using (app.is_staff() or (student_id = app.my_student_id() and deleted_at is null));
create policy charges_insert on public.charges for insert to authenticated with check (app.is_staff());
create policy charges_update on public.charges for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy payments_select on public.payments for select to authenticated
  using (app.is_staff() or (student_id = app.my_student_id() and deleted_at is null));
create policy payments_insert on public.payments for insert to authenticated with check (app.is_staff());
-- Secretaría corrige/anula cualquier pago (queda en audit_log). Con Director futuro: limitar a "mismo día" y exigir motivo.
create policy payments_update on public.payments for update to authenticated
  using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-DOC documentos ----------
create policy documents_select on public.documents for select to authenticated
  using (app.is_staff() or (student_id = app.my_student_id() and deleted_at is null));
create policy documents_insert on public.documents for insert to authenticated
  with check (app.is_staff() or (student_id = app.my_student_id() and status = 'uploaded'));
create policy documents_update on public.documents for update to authenticated
  using (app.is_staff() or (student_id = app.my_student_id() and status in ('missing','rejected')))
  with check (app.is_staff() or student_id = app.my_student_id());

-- ---------- ENT-THA / THR / EXA ----------
create policy theory_access_select on public.theory_access for select to authenticated
  using (app.is_staff() or (deleted_at is null and (student_id = app.my_student_id()
         or (app.is_profesor() and app.instructor_has_student(student_id)))));
create policy theory_access_insert on public.theory_access for insert to authenticated with check (app.is_staff());
create policy theory_access_update on public.theory_access for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy theory_results_select on public.theory_results for select to authenticated
  using (app.is_staff() or (deleted_at is null and (student_id = app.my_student_id()
         or (app.is_profesor() and app.instructor_has_student(student_id)))));
create policy theory_results_insert on public.theory_results for insert to authenticated with check (app.is_staff());
create policy theory_results_update on public.theory_results for update to authenticated using (app.is_staff()) with check (app.is_staff());

create policy exams_select on public.exams for select to authenticated
  using (app.is_staff() or (app.is_profesor() and deleted_at is null and app.instructor_has_student(student_id)));
create policy exams_insert on public.exams for insert to authenticated with check (app.is_staff());
create policy exams_update on public.exams for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-MSG mensajes ----------
create policy messages_select on public.messages for select to authenticated
  using (app.is_staff()
         or (deleted_at is null and (
              recipient_student_id = app.my_student_id()
              or (app.is_profesor() and channel = 'internal'
                  and (recipient_profile_id = auth.uid() or sent_by_profile_id = auth.uid())))));
create policy messages_insert on public.messages for insert to authenticated
  with check (app.is_staff()
              or (app.is_profesor() and channel = 'internal' and direction = 'outbound'
                  and sent_by_profile_id = auth.uid() and recipient_profile_id is not null));
create policy messages_update on public.messages for update to authenticated using (app.is_staff()) with check (app.is_staff());

-- ---------- ENT-AUD audit_log (R secretaría; escribe solo el trigger) ----------
create policy audit_log_select on public.audit_log for select to authenticated using (app.is_staff());

-- ---------- Vistas: acceso solo a usuarios autenticados ----------
do $$
declare v text;
begin
  for v in select viewname from pg_views where schemaname = 'public' loop
    execute format('revoke all on public.%I from anon, public', v);
    execute format('grant select on public.%I to authenticated, service_role', v);
  end loop;
end $$;
