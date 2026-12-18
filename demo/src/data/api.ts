// Contratos de la UI con la BD. Solo llamadas a RPC, vistas y tablas permitidas por RLS: ninguna regla de negocio aquí.
import type { PGlite } from '@electric-sql/pglite'
import { run, type Actor, type Row } from './engine'
import { ACTORS } from './actors'
import { commercialStart } from './scenario'

export const makeApi = (db: PGlite) => {
  const as = <T>(a: Actor, fn: (q: (s: string, p?: unknown[]) => Promise<Row[]>) => Promise<T>) => run(db, a, fn)
  return {
    // ---------- lectura común ----------
    school: (a: Actor) => as(a, async (q) => (await q('select * from v_school_settings_public'))[0]),
    instructors: (a: Actor) => as(a, (q) => q('select * from v_instructors_public order by first_name')),
    slots: (a: Actor, from: string, to: string, studentId: string | null, instructorId: string | null = null) =>
      as(a, (q) => q('select * from get_available_slots($1::timestamptz,$2::timestamptz,$3,$4)', [from, to, studentId, instructorId])),
    demoTarget: (a: Actor) => as(a, async (q) => (await q(`
      select $1::uuid as instructor_id, ${commercialStart} as starts_at,
             ${commercialStart} + make_interval(mins => default_lesson_minutes) as ends_at
      from v_school_settings_public`, [ACTORS.pablo.instructorId]))[0]),
    demoSlot: (a: Actor, studentId: string) => as(a, async (q) => (await q(`
      select slot.* from v_school_settings_public s
      cross join lateral get_available_slots(
        ${commercialStart}, ${commercialStart} + make_interval(mins => s.default_lesson_minutes), $1, $2
      ) slot`, [studentId, ACTORS.pablo.instructorId]))[0] as Row | undefined),

    // ---------- reglas: siempre RPC ----------
    book: (a: Actor, studentId: string, instructorId: string, startsAt: string) =>
      as(a, async (q) => (await q('select book_lesson($1,$2,$3::timestamptz) id', [studentId, instructorId, startsAt]))[0].id as string),
    cancel: (a: Actor, lessonId: string, reason: string | null = null) =>
      as(a, async (q) => (await q('select cancel_lesson($1,$2) consumes', [lessonId, reason]))[0].consumes as boolean),
    close: (a: Actor, lessonId: string, status: 'completed' | 'no_show', late: number | null = null) =>
      as(a, async (q) => (await q('select close_lesson($1,$2::lesson_status,$3) consumes', [lessonId, status, late]))[0].consumes as boolean),
    accept: (a: Actor, token: string) =>
      as(a, async (q) => (await q('select * from accept_waitlist_offer($1)', [token]))[0] as { result: string; lesson_id: string | null }),
    updateContact: (a: Actor, phone: string, email: string, address: string, city: string, cp: string) =>
      as(a, (q) => q('select update_my_contact($1,$2,$3,$4,$5)', [phone, email, address, city, cp])),

    // ---------- alumno ----------
    me: (a: Actor) => as(a, async (q) => (await q('select * from v_my_student'))[0]),
    myBalance: (a: Actor, sid: string) => as(a, async (q) => (await q('select * from v_student_balance where student_id=$1', [sid]))[0]),
    myPack: (a: Actor, sid: string) => as(a, async (q) => (await q('select * from v_pack_usage where student_id=$1 order by expires_at limit 1', [sid]))[0]),
    myProgress: (a: Actor, sid: string) => as(a, async (q) => (await q('select * from v_student_progress where student_id=$1', [sid]))[0]),
    completedLessons: (a: Actor, sid: string) => as(a, async (q) => (await q(`
      select count(*)::int as total from lessons
      where student_id = $1 and status = 'completed' and deleted_at is null`, [sid]))[0].total as number),
    mySkills: (a: Actor, sid: string) => as(a, (q) => q('select * from v_student_skill_progress where student_id=$1 order by avg_score', [sid])),
    myLessons: (a: Actor, sid: string) =>
      as(a, (q) => q(`select l.*, i.first_name||' '||i.last_name as instructor from lessons l
        join v_instructors_public i on i.id=l.instructor_id where l.student_id=$1 and l.deleted_at is null order by l.starts_at desc`, [sid])),
    myCharges: (a: Actor, sid: string) =>
      as(a, (q) => q(`select c.concept, c.due_date, s.* from v_charge_status s join charges c on c.id=s.charge_id where s.student_id=$1 order by c.due_date`, [sid])),
    myPayments: (a: Actor, sid: string) => as(a, (q) => q('select * from payments where student_id=$1 and deleted_at is null order by paid_at desc', [sid])),
    myEvaluations: (a: Actor) => as(a, (q) => q(`select e.* from v_my_evaluations e
      join lessons l on l.id = e.lesson_id order by l.ends_at desc, e.id limit 5`)),
    myOffers: (a: Actor) => as(a, (q) => q('select * from v_my_waitlist_offers order by expires_at desc')),
    myWaitEntry: (a: Actor, sid: string) => as(a, (q) => q(`select * from waitlist_entries where student_id=$1 and deleted_at is null order by created_at desc limit 1`, [sid])),
    joinWaitlist: (a: Actor, sid: string, weekdays: number[], start: string, end: string) =>
      as(a, (q) => q(`insert into waitlist_entries (student_id, preferred_weekdays, preferred_time_ranges, earliest_date)
        values ($1,$2::smallint[],$3::jsonb,current_date)`, [sid, `{${weekdays.join(',')}}`, JSON.stringify([{ start, end }])])),

    // ---------- profesor ----------
    instructorLessons: (a: Actor, iid: string) =>
      as(a, (q) => q(`select l.*, st.first_name||' '||st.last_name as student from lessons l
        left join v_instructor_students st on st.id=l.student_id
        where l.instructor_id=$1 and l.deleted_at is null and l.starts_at > now() - interval '3 days' order by l.starts_at`, [iid])),
    availability: (a: Actor, iid: string) => as(a, (q) => q('select * from instructor_availability where instructor_id=$1 and deleted_at is null order by kind, weekday, starts_at', [iid])),
    addBlock: (a: Actor, iid: string, startsAt: string, endsAt: string, reason: string) =>
      as(a, (q) => q(`insert into instructor_availability (instructor_id, kind, starts_at, ends_at, reason) values ($1,'block',$2::timestamptz,$3::timestamptz,$4)`, [iid, startsAt, endsAt, reason])),
    evaluate: (a: Actor, lessonId: string, iid: string, sid: string, overall: number, comment: string, internal: string, ready: boolean, skills: Record<string, number>) =>
      as(a, async (q) => {
        const ev = (await q(`insert into lesson_evaluations (lesson_id, instructor_id, student_id, overall_score, comment_for_student, internal_notes, ready_for_exam_proposed)
          values ($1,$2,$3,$4,$5,$6,$7) returning id`, [lessonId, iid, sid, overall, comment, internal, ready]))[0].id
        for (const [skill, score] of Object.entries(skills))
          await q('insert into lesson_evaluation_items (evaluation_id, skill, score) values ($1,$2::skill,$3)', [ev, skill, score])
      }),
    evaluatedLessonIds: (a: Actor, iid: string) => as(a, async (q) => new Set((await q('select lesson_id from lesson_evaluations where instructor_id=$1 and deleted_at is null', [iid])).map((r) => r.lesson_id as string))),

    // ---------- secretaría ----------
    allLessons: (a: Actor, from: string, to: string) =>
      as(a, (q) => q(`select l.*, s.first_name||' '||s.last_name as student, i.first_name||' '||i.last_name as instructor, v.brand||' '||v.model as vehicle
        from lessons l join students s on s.id=l.student_id join v_instructors_public i on i.id=l.instructor_id
        left join v_vehicles_public v on v.id=l.vehicle_id
        where l.deleted_at is null and l.starts_at >= $1::timestamptz and l.starts_at < $2::timestamptz order by l.starts_at`, [from, to])),
    releasedSlots: (a: Actor, from: string, to: string) =>
      as(a, (q) => q(`
        with released as (
          select distinct on (l.instructor_id, l.starts_at, l.ends_at) l.*
          from lessons l
          where l.deleted_at is null and l.status = 'cancelled_by_school'
            and l.starts_at > now() and l.starts_at >= $1::timestamptz and l.starts_at < $2::timestamptz
          order by l.instructor_id, l.starts_at, l.ends_at, l.cancelled_at desc nulls last, l.id
        )
        select r.*, ins.first_name || ' ' || ins.last_name as instructor,
               original.first_name || ' ' || original.last_name as student,
               o.id as offer_id, o.status as offer_status, o.expires_at as offer_expires_at,
               active.id as occupying_lesson_id,
               candidate.id as candidate_id, candidate.student as candidate_name,
               candidate.student_id as candidate_student_id,
               case when active.id is not null then 'occupied'
                    when o.status = 'open' and o.expires_at > now() then 'offered'
                    when not ins.is_active or ins.deleted_at is not null
                      or (r.vehicle_id is not null and vehicle.id is null) then 'unavailable'
                    else 'available' end as released_state
        from released r
        join instructors ins on ins.id = r.instructor_id
        join students original on original.id = r.student_id
        cross join v_school_settings_public settings
        cross join v_school_public school
        cross join lateral (
          select r.starts_at at time zone school.timezone as starts_local,
                 r.ends_at at time zone school.timezone as ends_local
        ) local
        left join vehicles vehicle on vehicle.id = r.vehicle_id
          and vehicle.deleted_at is null and vehicle.status = 'available'
        left join lateral (
          select l.id from lessons l
          where l.deleted_at is null and l.status = 'scheduled'
            and (l.instructor_id = r.instructor_id or l.vehicle_id = r.vehicle_id)
            and l.starts_at < r.ends_at and l.ends_at > r.starts_at
          order by l.starts_at, l.id limit 1
        ) active on true
        left join lateral (
          select o.id, o.status, o.expires_at from waitlist_offers o
          where o.deleted_at is null and o.instructor_id = r.instructor_id
            and o.starts_at < r.ends_at and o.ends_at > r.starts_at
          order by (o.status = 'open' and o.expires_at > now()) desc, o.created_at desc, o.id
          limit 1
        ) o on true
        left join lateral (
          select w.id, w.student_id, s.first_name || ' ' || s.last_name as student
          from waitlist_entries w join students s on s.id = w.student_id
          where w.deleted_at is null and w.status in ('waiting', 'offered') and s.deleted_at is null
            and s.status in ('active', 'ready_for_exam') and s.license_type = any(ins.license_types)
            and not exists (
              select 1 from waitlist_offer_recipients recipient
              join waitlist_offers invitation on invitation.id = recipient.offer_id
              where recipient.entry_id = w.id and recipient.deleted_at is null and recipient.status = 'notified'
                and invitation.deleted_at is null and invitation.status = 'open' and invitation.expires_at > now()
            )
            and (w.preferred_instructor_id is null or w.preferred_instructor_id = r.instructor_id)
            and (w.earliest_date is null or w.earliest_date <= local.starts_local::date)
            and (w.latest_date is null or w.latest_date >= local.starts_local::date)
            and (coalesce(cardinality(w.preferred_weekdays), 0) = 0
              or extract(isodow from local.starts_local)::smallint = any(w.preferred_weekdays))
            and (coalesce(jsonb_array_length(w.preferred_time_ranges), 0) = 0 or exists (
              select 1 from jsonb_array_elements(w.preferred_time_ranges) as preferences(time_range)
              where local.starts_local::time >= (preferences.time_range->>'start')::time
                and local.ends_local::time <= (preferences.time_range->>'end')::time
            ))
            and not exists (
              select 1 from lessons l where l.student_id = s.id and l.status = 'scheduled'
                and l.deleted_at is null and l.starts_at < r.ends_at and l.ends_at > r.starts_at
            )
            and (select count(*) from lessons l where l.student_id = s.id and l.status = 'scheduled'
                   and l.deleted_at is null and l.starts_at > now()) < settings.max_active_bookings_per_student
          order by w.created_at, w.id limit 1
        ) candidate on active.id is null
        order by r.starts_at, r.instructor_id
      `, [from, to])),
    students: (a: Actor) =>
      as(a, (q) => q(`select s.id, s.first_name, s.last_name, s.email, s.phone, s.status, s.license_type, coalesce(b.debt_cents,0) debt_cents,
          p.lessons_remaining, p.lessons_total, p.lessons_reserved
        from students s left join v_student_balance b on b.student_id=s.id
        left join v_pack_usage p on p.student_id=s.id where s.deleted_at is null order by s.first_name`)),
    openCharges: (a: Actor) =>
      as(a, (q) => q(`select s.*, c.concept, st.first_name||' '||st.last_name as student from v_charge_status s join charges c on c.id=s.charge_id
        join students st on st.id=s.student_id where s.pending_cents>0 order by c.due_date`)),
    registerPayment: (a: Actor, profileId: string, studentId: string, chargeId: string, cents: number, method: string) =>
      as(a, (q) => q(`insert into payments (student_id, charge_id, amount_cents, method, registered_by_profile_id) values ($1,$2,$3,$4::payment_method,$5)`,
        [studentId, chargeId, cents, method, profileId])),
    waitlist: (a: Actor) =>
      as(a, (q) => q(`select w.*, s.first_name||' '||s.last_name as student from waitlist_entries w join students s on s.id=w.student_id
        where w.deleted_at is null and w.status in ('waiting','offered') order by w.created_at`)),
    /** Publica el hueco como oferta y genera el enlace de un solo uso (el token solo se devuelve una vez). */
    offerSlot: (a: Actor, profileId: string, entryId: string, instructorId: string, vehicleId: string | null, startsAt: string, endsAt: string) =>
      as(a, async (q) => {
        const o = (await q(`insert into waitlist_offers (instructor_id, vehicle_id, starts_at, ends_at, expires_at, created_by_profile_id)
          values ($1,$2,$3::timestamptz,$4::timestamptz, now() + interval '2 hours', $5) returning id`, [instructorId, vehicleId, startsAt, endsAt, profileId]))[0].id
        return (await q('select create_waitlist_offer_recipient($1,$2) token', [o, entryId]))[0].token as string
      }),
  }
}
export type Api = ReturnType<typeof makeApi>
