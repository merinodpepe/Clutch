import { afterAll, beforeAll, expect, it } from 'vitest'
import { bootDemo } from './sources'
import { bookingWindow, DEMO_CLOSABLE_LESSON_ID } from './scenario'
import { makeApi } from './api'
import { ACTORS } from './actors'

let db: Awaited<ReturnType<typeof bootDemo>>
let api: ReturnType<typeof makeApi>
beforeAll(async () => {
  db = await bootDemo()
  api = makeApi(db)
})
afterAll(() => db?.close())
const { sara, pablo, ana, carla } = ACTORS
const iso = (d: number) => new Date(Date.now() + d * 864e5).toISOString()

it('lecturas de los tres roles funcionan con RLS', async () => {
  expect((await api.students(sara)).length).toBeGreaterThan(2)
  expect((await api.allLessons(sara, iso(-30), iso(30))).length).toBeGreaterThan(0)
  expect((await api.openCharges(sara)).length).toBeGreaterThan(0)
  expect((await api.waitlist(sara)).length).toBe(2)
  expect((await api.myLessons(ana, ana.studentId)).length).toBeGreaterThan(3)
  expect((await api.myCharges(ana, ana.studentId)).length).toBe(2)
  expect((await api.myPack(ana, ana.studentId)).lessons_total).toBe(10)
  expect((await api.myProgress(ana, ana.studentId)).evaluations_count).toBeGreaterThan(0)
  expect((await api.mySkills(ana, ana.studentId)).length).toBeGreaterThan(0)
  expect((await api.myEvaluations(ana)).length).toBeGreaterThan(0)
  expect((await api.instructorLessons(pablo, pablo.instructorId)).length).toBeGreaterThanOrEqual(0)
  expect((await api.availability(pablo, pablo.instructorId)).length).toBeGreaterThan(0)
  expect((await api.myWaitEntry(carla, carla.studentId))[0].status).toBe('waiting')
})

it.each([1, 2])('reinicio %i: una única plaza pasa de Ana a Carla y conserva el historial', async () => {
  const localDb = await bootDemo()
  const demo = makeApi(localDb)
  try {
    const target = await demo.demoTarget(ana)
    const slot = await demo.demoSlot(ana, ana.studentId)
    expect(slot).toMatchObject(target)
    expect(new Date(slot!.starts_at).toLocaleTimeString('es-ES', {
      hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid',
    })).toBe('16:00')
    expect(await demo.myPack(ana, ana.studentId)).toMatchObject({ lessons_remaining: 6, lessons_used: 4 })

    const lesson = await demo.book(ana, ana.studentId, slot!.instructor_id, new Date(slot!.starts_at).toISOString())
    expect(await demo.myPack(ana, ana.studentId)).toMatchObject({ lessons_remaining: 6 })
    expect(await demo.demoSlot(ana, ana.studentId)).toBeUndefined()
    await expect(demo.book(ana, ana.studentId, slot!.instructor_id, new Date(slot!.starts_at).toISOString()))
      .rejects.toMatchObject({ key: 'slot_unavailable' })
    expect(await demo.cancel(sara, lesson, 'Demo')).toBe(false)

    const released = async () => (await demo.releasedSlots(sara, iso(0), iso(7))).find((row) => row.id === lesson)!
    const candidate = await released()
    expect(candidate).toMatchObject({ released_state: 'available', candidate_student_id: carla.studentId })
    expect((await demo.waitlist(sara))[0].student_id).not.toBe(carla.studentId)
    const token = await demo.offerSlot(sara, sara.uid, candidate.candidate_id, candidate.instructor_id,
      candidate.vehicle_id, new Date(candidate.starts_at).toISOString(), new Date(candidate.ends_at).toISOString())
    expect(await released()).toMatchObject({ released_state: 'offered', offer_status: 'open' })
    expect((await demo.myOffers(carla))[0]).toMatchObject({ offer_status: 'open', recipient_status: 'notified' })
    expect(await demo.accept(ana, token)).toMatchObject({ result: 'invalid' })

    const accepted = await demo.accept(carla, token)
    expect(accepted.result).toBe('booked')
    expect(await demo.accept(carla, token)).toMatchObject({ result: 'invalid', lesson_id: null })
    expect(await released()).toMatchObject({
      released_state: 'occupied', offer_status: 'filled', occupying_lesson_id: accepted.lesson_id,
    })
    expect((await demo.myWaitEntry(carla, carla.studentId))[0]).toMatchObject({ status: 'booked' })
    const atThatTime = (await demo.allLessons(sara, iso(0), iso(7)))
      .filter((l) => l.instructor_id === slot!.instructor_id && +new Date(l.starts_at) === +new Date(slot!.starts_at))
    expect(atThatTime).toHaveLength(2)
    expect(atThatTime.filter((l) => l.status === 'scheduled')).toMatchObject([{ id: accepted.lesson_id, student_id: carla.studentId }])
    expect(atThatTime).toContainEqual(expect.objectContaining({ id: lesson, status: 'cancelled_by_school' }))
    const teacherLessons = await demo.instructorLessons(pablo, pablo.instructorId)
    expect(teacherLessons).toContainEqual(expect.objectContaining({ id: accepted.lesson_id, student_id: carla.studentId }))
  } finally {
    await localDb.close()
  }
}, 30_000)

it('agenda adicional: hueco de Paula liberado sin candidatos y jornada sin prácticas', async () => {
  const lessons = await api.allLessons(sara, iso(0), iso(7))
  const beto = lessons.find((l) => l.id === 'f2000000-0000-4000-8000-000000000010')!
  await api.cancel(sara, beto.id)
  const released = await api.releasedSlots(sara, iso(0), iso(7))
  expect(released).toContainEqual(expect.objectContaining({ id: beto.id, released_state: 'available', candidate_id: null }))
  const replacement = await api.book(sara, beto.student_id, beto.instructor_id, new Date(beto.starts_at).toISOString())
  expect(await api.releasedSlots(sara, iso(0), iso(7))).toContainEqual(expect.objectContaining({
    id: beto.id, released_state: 'occupied', occupying_lesson_id: replacement, offer_status: null,
  }))
  expect(await api.allLessons(sara, iso(8), iso(9))).toEqual([])
})

it('el primer hueco general de la lista tiene margen para confirmar', async () => {
  const { from, to } = bookingWindow()
  const slots = await api.slots(ana, from, to, ana.studentId)
  const first = slots.sort((a, b) => +new Date(a.starts_at) - +new Date(b.starts_at))[0]
  expect(+new Date(first.starts_at)).toBeGreaterThanOrEqual(+new Date(from))
  const id = await api.book(ana, ana.studentId, first.instructor_id, new Date(first.starts_at).toISOString())
  expect(await api.myLessons(ana, ana.studentId)).toContainEqual(expect.objectContaining({ id, status: 'scheduled' }))
  expect(await api.myPack(ana, ana.studentId)).toMatchObject({ lessons_remaining: 6 })
})

it('Pablo cierra una práctica anterior y Ana ve 5 créditos y una evaluación nueva', async () => {
  const progress = await api.myProgress(ana, ana.studentId)
  const before = await api.myPack(ana, ana.studentId)
  expect(before.lessons_remaining).toBe(6)
  expect(await api.completedLessons(ana, ana.studentId)).toBe(3)
  expect(await api.close(pablo, DEMO_CLOSABLE_LESSON_ID, 'completed')).toBe(true)
  expect(await api.myPack(ana, ana.studentId)).toMatchObject({ lessons_remaining: 5, lessons_used: 5 })
  expect(await api.completedLessons(ana, ana.studentId)).toBe(4)
  await api.evaluate(pablo, DEMO_CLOSABLE_LESSON_ID, pablo.instructorId, ana.studentId,
    5, 'Buena anticipación en las rotondas.', '', false, { roundabouts: 5 })
  expect((await api.myProgress(ana, ana.studentId)).evaluations_count).toBe(progress.evaluations_count + 1)
  expect((await api.myEvaluations(ana))[0]).toMatchObject({ lesson_id: DEMO_CLOSABLE_LESSON_ID, overall_score: 5 })
  expect(await api.mySkills(ana, ana.studentId)).toContainEqual(expect.objectContaining({ skill: 'roundabouts', last_score: 5 }))
})

it('pago: reduce deuda desde la vista', async () => {
  const before = (await api.myBalance(ana, ana.studentId)).debt_cents
  const ch = (await api.openCharges(sara)).find((c) => c.student_id === ana.studentId)!
  await api.registerPayment(sara, sara.uid, ana.studentId, ch.charge_id, 5000, 'cash')
  expect((await api.myBalance(ana, ana.studentId)).debt_cents).toBe(before - 5000)
})
