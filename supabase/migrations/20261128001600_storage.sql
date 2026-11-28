-- 20261128001600_storage.sql — bucket privado `documents` (Supabase Storage). Ruta del objeto: {student_id}/{document_id}
-- Solo se ejecuta si existe el esquema storage (no existe en Postgres plano).

do $$
begin
  if to_regclass('storage.buckets') is null then
    raise notice 'storage schema not found: skipping bucket setup';
    return;
  end if;

  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('documents', 'documents', false, 5242880, array['application/pdf','image/jpeg','image/png'])
  on conflict (id) do update set public = false, file_size_limit = 5242880,
        allowed_mime_types = array['application/pdf','image/jpeg','image/png'];

  -- Staff: leer/subir/reemplazar cualquier documento
  execute $p$create policy documents_staff_select on storage.objects for select to authenticated
             using (bucket_id = 'documents' and app.is_staff())$p$;
  execute $p$create policy documents_staff_insert on storage.objects for insert to authenticated
             with check (bucket_id = 'documents' and app.is_staff())$p$;
  execute $p$create policy documents_staff_update on storage.objects for update to authenticated
             using (bucket_id = 'documents' and app.is_staff()) with check (bucket_id = 'documents' and app.is_staff())$p$;
  -- Alumno: solo su carpeta {student_id}/
  execute $p$create policy documents_student_select on storage.objects for select to authenticated
             using (bucket_id = 'documents' and (storage.foldername(name))[1] = app.my_student_id()::text)$p$;
  execute $p$create policy documents_student_insert on storage.objects for insert to authenticated
             with check (bucket_id = 'documents' and (storage.foldername(name))[1] = app.my_student_id()::text)$p$;
end $$;
