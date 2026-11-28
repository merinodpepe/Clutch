-- Genera docs/database/REFERENCE.md a partir del esquema REAL (lo invoca scripts/db-test.sh --reference).
-- No editar el .md a mano: se regenera.
\pset tuples_only on
\pset format unaligned
\pset footer off
select '# Referencia del esquema (generada)';
select '';
select '> Generado automáticamente desde las migraciones por `scripts/db-test.sh --reference`. **No editar a mano.** Las decisiones y el porqué están en [README.md](README.md).';
select '';
with ent(t, id, ord) as (values
 ('school_profile','ENT-SCH',1),('profiles','ENT-USR',2),('secretaries','ENT-SEC',27),('school_settings','ENT-SET',3),('price_items','ENT-PRC',4),('message_templates','ENT-TPL',5),
 ('students','ENT-STU',6),('leads','ENT-LEA',7),('instructors','ENT-INS',8),('vehicles','ENT-VEH',9),('vehicle_incidents','ENT-VIN',10),
 ('instructor_availability','ENT-AVA',11),('lessons','ENT-LES',12),('waitlist_entries','ENT-WAI',13),('waitlist_offers','ENT-WOF',14),
 ('waitlist_offer_recipients','ENT-WOR',15),('lesson_evaluations','ENT-EVA',16),('lesson_evaluation_items','ENT-EVI',17),('lesson_packs','ENT-PCK',18),
 ('charges','ENT-CHG',19),('payments','ENT-PAY',20),('documents','ENT-DOC',21),('theory_access','ENT-THA',22),('theory_results','ENT-THR',23),
 ('exams','ENT-EXA',24),('messages','ENT-MSG',25),('audit_log','ENT-AUD',26))
select E'## ' || e.id || ' · `' || e.t || E'`\n\n| Columna | Tipo | Null | Por defecto | Referencia / nota |\n|---|---|---|---|---|\n' ||
  (select string_agg(format('| `%s` | %s | %s | %s | %s |', a.attname, format_type(a.atttypid, a.atttypmod),
        case when a.attnotnull then 'no' else 'sí' end,
        coalesce('`' || replace(pg_get_expr(d.adbin, d.adrelid), '|', '\|') || '`', ''),
        coalesce((select string_agg('→ `' || cf.relname || '`', ', ') from pg_constraint c join pg_class cf on cf.oid = c.confrelid
                  where c.conrelid = a.attrelid and c.contype = 'f' and a.attnum = any (c.conkey)), '')
        || case when exists (select 1 from pg_constraint c where c.conrelid = a.attrelid and c.contype = 'p' and a.attnum = any (c.conkey)) then ' PK' else '' end),
        E'\n' order by a.attnum)
   from pg_attribute a left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
   where a.attrelid = ('public.' || e.t)::regclass and a.attnum > 0 and not a.attisdropped) ||
  coalesce(E'\n\n**Restricciones:** ' || (select string_agg('`' || c.conname || '`', ', ' order by c.conname) from pg_constraint c
        where c.conrelid = ('public.' || e.t)::regclass and c.contype in ('c','x','u')), '') ||
  coalesce(E'\n\n**Índices únicos parciales:** ' || (select string_agg('`' || i.indexname || '`', ', ' order by i.indexname) from pg_indexes i
        where i.schemaname = 'public' and i.tablename = e.t and i.indexdef like 'CREATE UNIQUE%' and i.indexname not like '%\_pkey'), '') || E'\n'
from ent e order by e.ord;

select E'## Enums (tipos Postgres)\n\n| Tipo | Valores |\n|---|---|';
select format('| `%s` | %s |', t.typname, (select string_agg('`' || e.enumlabel || '`', ', ' order by e.enumsortorder) from pg_enum e where e.enumtypid = t.oid))
from pg_type t join pg_namespace n on n.oid = t.typnamespace where n.nspname = 'public' and t.typtype = 'e' order by t.typname;
select '';
select E'## Vistas\n\n| Vista | Acceso | Para qué |\n|---|---|---|';
select format('| `%s` | %s | %s |', c.relname,
   case when c.reloptions::text like '%security_invoker=true%' then 'RLS del usuario (security_invoker)' else 'filtra por `auth.uid()` dentro de la vista' end,
   coalesce(obj_description(c.oid), ''))
from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relkind = 'v' order by c.relname;
select '';
select E'## Funciones RPC (esquema `public`)\n\n| Función | Devuelve | Qué hace |\n|---|---|---|';
select format('| `%s(%s)` | `%s` | %s |', p.proname, pg_get_function_arguments(p.oid), pg_get_function_result(p.oid), replace(coalesce(obj_description(p.oid, 'pg_proc'), ''), '|', '\|'))
from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' order by p.proname;
select '';
select E'## Políticas RLS\n\n| Tabla | Política | Operación | Quién |\n|---|---|---|---|';
select format('| `%s` | `%s` | %s | `%s` |', tablename, policyname, cmd, replace(coalesce(qual, with_check), '|', '\|'))
from pg_policies where schemaname = 'public' order by tablename, policyname;
