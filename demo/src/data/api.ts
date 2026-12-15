// Contratos de la UI con la BD. Solo llamadas a RPC, vistas y tablas permitidas por RLS: ninguna regla de negocio aquí.
import type { PGlite } from '@electric-sql/pglite'
import { run, type Actor, type Row } from './engine'

export const makeApi = (db: PGlite) => {
  const as = <T>(a: Actor, fn: (q: (s: string, p?: unknown[]) => Promise<Row[]>) => Promise<T>) => run(db, a, fn)
  return {
    // ---------- lectura común ----------
    school: (a: Actor) => as(a, async (q) => (await q('select * from v_school_settings_public'))[0]),
    instructors: (a: Actor) => as(a, (q) => q('select * from v_instructors_public order by first_name')),
    slots: (a: Actor, from: string, to: string, studentId: string | null, instructorId: string | null = null) =>
      as(a, (q) => q('select * from get_available_slots($1::timestamptz,$2::timestamptz,$3,$4)', [from, to, studentId, instructorId])),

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
    mySkills: (a: Actor, sid: string) => as(a, (q) => q('select * from v_student_skill_progress where student_id=$1 order by avg_score', [sid])),
    myLessons: (a: Actor, sid: string) =>
      as(a, (q) => q(`select l.*, i.first_name||' '||i.last_name as instructor from lessons l
        join v_instructors_public i on i.id=l.instructor_id where l.student_id=$1 and l.deleted_at is null order by l.starts_at desc`, [sid])),
    myCharges: (a: Actor, sid: string) =>
      as(a, (q) => q(`select c.concept, c.due_date, s.* from v_charge_status s join charges c on c.id=s.charge_id where s.student_id=$1 order by c.due_date`, [sid])),
    myPayments: (a: Actor, sid: string) => as(a, (q) => q('select * from payments where student_id=$1 and deleted_at is null order by paid_at desc', [sid])),
    myEvaluations: (a: Actor) => as(a, (q) => q('select * from v_my_evaluations order by 1 desc limit 5')),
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
