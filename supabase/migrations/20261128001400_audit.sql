-- 20261128001400_audit.sql — registro de acciones sensibles en audit_log (ENT-AUD)
-- Trigger genérico. Argumentos opcionales (TG_ARGV) = lista blanca de columnas a registrar; se usa en
-- tablas con datos personales (profiles, students) para que el log no copie PII. En UPDATE solo se
-- guardan las columnas que cambian.

create function app.audit_row() returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_entity public.entity_ref;
  v_id uuid;
  v_new jsonb; v_old jsonb; v_before jsonb := null; v_after jsonb := null;
  v_action text; k text;
begin
  v_entity := case tg_table_name
    when 'school_profile' then 'sch' when 'profiles' then 'usr' when 'school_settings' then 'set'
    when 'price_items' then 'prc' when 'students' then 'stu' when 'lessons' then 'les'
    when 'lesson_packs' then 'pck' when 'charges' then 'chg' when 'payments' then 'pay' when 'documents' then 'doc'
    end::public.entity_ref;
  v_new := to_jsonb(new);
  v_id := case when tg_table_name in ('school_profile','school_settings')
               then '00000000-0000-0000-0000-000000000001'::uuid else (v_new ->> 'id')::uuid end;
  if tg_argv is not null and cardinality(tg_argv) > 0 then
    select coalesce(jsonb_object_agg(key, value), '{}') into v_new from jsonb_each(v_new) where key = any (tg_argv);
  end if;
  v_new := v_new - 'updated_at';

  if tg_op = 'INSERT' then
    v_action := tg_table_name || '.insert'; v_after := v_new;
  else
    v_old := to_jsonb(old);
    if tg_argv is not null and cardinality(tg_argv) > 0 then
      select coalesce(jsonb_object_agg(key, value), '{}') into v_old from jsonb_each(v_old) where key = any (tg_argv);
    end if;
    v_old := v_old - 'updated_at';
    v_before := '{}'; v_after := '{}';
    for k in select key from jsonb_each(v_new) loop
      if v_new -> k is distinct from v_old -> k then
        v_before := v_before || jsonb_build_object(k, v_old -> k);
        v_after  := v_after  || jsonb_build_object(k, v_new -> k);
      end if;
    end loop;
    if v_after = '{}' then return null; end if;          -- nada relevante cambió
    v_action := tg_table_name || case when (to_jsonb(old) ->> 'deleted_at') is null and (to_jsonb(new) ->> 'deleted_at') is not null
                                      then '.soft_delete' else '.update' end;
  end if;

  insert into public.audit_log (actor_profile_id, actor_kind, action, entity, entity_id, before, after)
  values (auth.uid(), app.actor_kind(), v_action, v_entity, v_id, v_before, v_after);
  return null;
end $$;

create trigger school_profile_audit  after insert or update on public.school_profile  for each row execute function app.audit_row();
create trigger school_settings_audit after insert or update on public.school_settings for each row execute function app.audit_row();
create trigger price_items_audit     after insert or update on public.price_items     for each row execute function app.audit_row();
create trigger charges_audit         after insert or update on public.charges         for each row execute function app.audit_row();
create trigger payments_audit        after insert or update on public.payments        for each row execute function app.audit_row();
create trigger lesson_packs_audit    after insert or update on public.lesson_packs    for each row execute function app.audit_row();
create trigger lessons_audit         after insert or update on public.lessons         for each row execute function app.audit_row();
create trigger documents_audit       after insert or update on public.documents       for each row execute function app.audit_row('status','doc_type','student_id','deleted_at','rejection_reason');
create trigger profiles_audit        after insert or update on public.profiles        for each row execute function app.audit_row('role','is_active','deleted_at');
create trigger students_audit        after insert or update on public.students        for each row execute function app.audit_row('status','assigned_instructor_id','deleted_at');
