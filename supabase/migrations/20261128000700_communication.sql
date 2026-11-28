-- 20261128000700_communication.sql — MOD-COM: ENT-MSG (ENT-TPL está en config)

create table public.messages (
  id                      uuid primary key default gen_random_uuid(),
  channel                 public.channel not null,
  direction               public.message_direction not null,
  recipient_student_id    uuid references public.students(id),
  recipient_instructor_id uuid references public.instructors(id),
  recipient_lead_id       uuid references public.leads(id),
  recipient_profile_id    uuid references public.profiles(id),
  template_id             uuid references public.message_templates(id),
  trigger                 public.message_trigger not null,
  body                    text not null,
  status                  public.message_status not null default 'queued',
  related_entity          public.entity_ref,
  related_id              uuid,
  sent_by_profile_id      uuid references public.profiles(id),   -- null = automático/IA
  provider_message_id     text,
  sent_at                 timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  deleted_at              timestamptz,
  constraint messages_one_counterpart check (
    num_nonnulls(recipient_student_id, recipient_instructor_id, recipient_lead_id, recipient_profile_id) = 1),
  constraint messages_related_pair check ((related_entity is null) = (related_id is null))
);
create index messages_student_idx on public.messages (recipient_student_id, created_at desc);
create index messages_instructor_idx on public.messages (recipient_instructor_id);
create index messages_lead_idx on public.messages (recipient_lead_id);
create index messages_profile_idx on public.messages (recipient_profile_id);
create index messages_template_idx on public.messages (template_id);
create index messages_sent_by_idx on public.messages (sent_by_profile_id);
create unique index messages_provider_key on public.messages (provider_message_id) where provider_message_id is not null; -- webhooks idempotentes

select app.attach_updated_at('public.messages');
