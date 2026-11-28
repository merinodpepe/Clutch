-- 20261128120400_views.sql
-- Capa 5: vistas derivadas (conventions.md #10). security_invoker = true: respetan RLS del llamante.

-- Contadores de créditos de un bono. SECURITY DEFINER para que el profesor (alcance rel) vea los
-- créditos totales aunque RLS solo le deje ver sus propias prácticas.
create or replace function public.pack_consumed(p_pack_id uuid)
returns integer
language plpgsql stable security definer set search_path = ''
as $$
begin
  return (select count(*)::int from public.lessons l
          where l.pack_id = p_pack_id and l.deleted_at is null and l.consumes_credit is true);
end;
$$;

create or replace function public.pack_scheduled(p_pack_id uuid)
returns integer
language plpgsql stable security definer set search_path = ''
as $$
begin
  return (select count(*)::int from public.lessons l
          where l.pack_id = p_pack_id and l.deleted_at is null and l.status = 'scheduled');
end;
$$;

revoke all on function public.pack_consumed(uuid), public.pack_scheduled(uuid) from public, anon, authenticated;
grant execute on function public.pack_consumed(uuid), public.pack_scheduled(uuid) to authenticated, service_role;

-- deuda = Σ charges − Σ payments por alumno. El profesor no ve nada (staff o el propio alumno).
create view public.v_student_balance with (security_invoker = true) as
select
  s.id as student_id,
  coalesce(c.total, 0)::bigint as charged_cents,
  coalesce(p.total, 0)::bigint as paid_cents,
  (coalesce(c.total, 0) - coalesce(p.total, 0))::bigint as balance_cents
from public.students s
left join (select student_id, sum(amount_cents) as total from public.charges
           where deleted_at is null group by student_id) c on c.student_id = s.id
left join (select student_id, sum(amount_cents) as total from public.payments
           where deleted_at is null group by student_id) p on p.student_id = s.id
where s.deleted_at is null
  and (public.is_staff() or s.id = public.current_student_id());
comment on view public.v_student_balance is 'conventions #10: deuda = Σcharges − Σpayments (pagos incluyen refunds negativos).';

-- créditos restantes = lessons_total − prácticas con consumes_credit = true vinculadas al bono.
create view public.v_pack_usage with (security_invoker = true) as
select
  p.id as pack_id,
  p.student_id,
  p.name,
  p.lessons_total,
  u.used as lessons_used,
  u.sched as lessons_scheduled,
  (p.lessons_total - u.used) as lessons_remaining,
  (p.lessons_total - u.used - u.sched) as lessons_unbooked,
  p.purchased_at,
  p.expires_at
from public.lesson_packs p
cross join lateral (select public.pack_consumed(p.id) as used, public.pack_scheduled(p.id) as sched) u
where p.deleted_at is null;
comment on view public.v_pack_usage is 'conventions #10: lessons_remaining = total − consumidas; lessons_unbooked además descuenta las scheduled vinculadas.';

-- Estado del cargo (ENUM-CHARGE_STATUS). Precedencia: paid > overdue > partially_paid > pending.
create view public.v_charge_status with (security_invoker = true) as
select
  c.id as charge_id,
  c.student_id,
  c.concept,
  c.amount_cents,
  c.due_date,
  coalesce(pm.paid, 0)::bigint as paid_cents,
  (c.amount_cents - coalesce(pm.paid, 0))::bigint as pending_cents,
  case
    when coalesce(pm.paid, 0) >= c.amount_cents then 'paid'::public.charge_status
    when c.due_date < public.school_local_date() then 'overdue'::public.charge_status
    when coalesce(pm.paid, 0) > 0 then 'partially_paid'::public.charge_status
    else 'pending'::public.charge_status
  end as status
from public.charges c
left join (select charge_id, sum(amount_cents) as paid from public.payments
           where deleted_at is null and charge_id is not null group by charge_id) pm on pm.charge_id = c.id
where c.deleted_at is null;
comment on view public.v_charge_status is 'conventions #10: estado calculado a partir de pagos; overdue = vencido con importe pendiente.';

-- Agregados de evaluaciones por alumno y habilidad.
create view public.v_student_progress with (security_invoker = true) as
with items as (
  select e.student_id, i.skill, i.score, l.starts_at as evaluated_at,
         row_number() over (partition by e.student_id, i.skill order by l.starts_at desc, e.created_at desc) as rn
  from public.lesson_evaluation_items i
  join public.lesson_evaluations e on e.id = i.evaluation_id and e.deleted_at is null
  join public.lessons l on l.id = e.lesson_id
  where i.deleted_at is null
)
select
  student_id,
  skill,
  count(*)::int as evaluations_count,
  round(avg(score)::numeric, 2) as avg_score,
  max(score) filter (where rn = 1) as last_score,
  max(evaluated_at) as last_evaluated_at,
  round((avg(score) filter (where rn <= 3))::numeric, 2) as avg_score_last3
from items
group by student_id, skill;
comment on view public.v_student_progress is 'conventions #10: agregados de evaluaciones por habilidad (media, última nota, media de las 3 últimas).';

revoke all on public.v_student_balance, public.v_pack_usage, public.v_charge_status, public.v_student_progress from anon, authenticated;
grant select on public.v_student_balance, public.v_pack_usage, public.v_charge_status, public.v_student_progress to authenticated, service_role;
