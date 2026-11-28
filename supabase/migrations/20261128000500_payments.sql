-- 20261128000500_payments.sql — MOD-PAY: ENT-CHG, ENT-PCK, ENT-PAY
-- Dinero siempre en céntimos (integer). Deuda/estado/créditos NO se almacenan: ver vistas.

-- ENT-CHG · charges
create table public.charges (
  id             uuid primary key default gen_random_uuid(),
  student_id     uuid not null references public.students(id),
  price_item_id  uuid references public.price_items(id),
  concept        public.charge_concept not null,
  description    text,
  amount_cents   integer not null check (amount_cents > 0),
  due_date       date not null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz
);
create index charges_student_idx on public.charges (student_id) where deleted_at is null;
create index charges_due_idx on public.charges (due_date) where deleted_at is null;
create index charges_price_item_idx on public.charges (price_item_id);

-- ENT-PCK · lesson_packs
create table public.lesson_packs (
  id             uuid primary key default gen_random_uuid(),
  student_id     uuid not null references public.students(id),
  price_item_id  uuid references public.price_items(id),
  charge_id      uuid references public.charges(id),
  name           text not null,
  lessons_total  integer not null check (lessons_total > 0),
  purchased_at   date not null default current_date,
  expires_at     date,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  constraint lesson_packs_expiry check (expires_at is null or expires_at >= purchased_at)
);
create index lesson_packs_student_idx on public.lesson_packs (student_id) where deleted_at is null;
create index lesson_packs_charge_idx on public.lesson_packs (charge_id);
create index lesson_packs_price_item_idx on public.lesson_packs (price_item_id);

-- ENT-PAY · payments
-- Devoluciones: method = 'refund' con importe NEGATIVO; el resto, importe positivo.
create table public.payments (
  id                       uuid primary key default gen_random_uuid(),
  student_id               uuid not null references public.students(id),
  charge_id                uuid references public.charges(id),
  amount_cents             integer not null,
  method                   public.payment_method not null,
  paid_at                  timestamptz not null default now(),
  receipt_number           text,
  registered_by_profile_id uuid not null references public.profiles(id),
  external_ref             text,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  deleted_at               timestamptz,
  constraint payments_amount_sign check (
    (method = 'refund' and amount_cents < 0) or (method <> 'refund' and amount_cents > 0))
);
create index payments_student_idx on public.payments (student_id) where deleted_at is null;
create index payments_charge_idx on public.payments (charge_id) where deleted_at is null;
create index payments_registered_by_idx on public.payments (registered_by_profile_id);
create unique index payments_receipt_key on public.payments (receipt_number) where receipt_number is not null and deleted_at is null;
create unique index payments_external_ref_key on public.payments (external_ref) where external_ref is not null and deleted_at is null; -- idempotencia de webhooks

select app.attach_updated_at('public.charges');
select app.attach_updated_at('public.lesson_packs');
select app.attach_updated_at('public.payments');
