import { beforeAll, expect, it } from 'vitest'
import fs from 'node:fs'
import { boot } from './engine'
import { makeApi } from './api'
import { ACTORS, SERVICE } from './actors'

const R = new URL('../../../supabase/', import.meta.url).pathname
let api: ReturnType<typeof makeApi>
beforeAll(async () => {
  const db = await boot({ stub: fs.readFileSync(R + 'tests/support/00_supabase_stub.sql', 'utf8'), migrations: fs.readdirSync(R + 'migrations').sort().map((f) => fs.readFileSync(R + 'migrations/' + f, 'utf8')), seed: fs.readFileSync(R + 'seed.sql', 'utf8') })
  api = makeApi(db)
})
const { sara, pablo, ana, carla } = ACTORS
const iso = (d: number) => new Date(Date.now() + d * 864e5).toISOString()

it('lecturas de los tres roles funcionan con RLS', async () => {
  expect((await api.students(sara)).length).toBeGreaterThan(2)
  expect((await api.allLessons(sara, iso(-30), iso(30))).length).toBeGreaterThan(0)
  expect((await api.openCharges(sara)).length).toBeGreaterThan(0)
  expect((await api.waitlist(sara)).length).toBe(1)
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

it('flujo hueco liberado: Secretaría cancela, ofrece, Carla acepta una sola vez', async () => {
  const lessons = await api.allLessons(sara, iso(0), iso(30))
  const beto = lessons.find((l) => l.status === 'scheduled')!
  await api.cancel(sara, beto.id, 'demo')
  const entry = (await api.waitlist(sara))[0]
  const token = await api.offerSlot(sara, sara.uid, entry.id, beto.instructor_id, beto.vehicle_id, beto.starts_at.toISOString?.() ?? beto.starts_at, beto.ends_at.toISOString?.() ?? beto.ends_at)
  expect(token.length).toBeGreaterThan(20)
  expect((await api.myOffers(carla)).length).toBe(1)
  const r1 = await api.accept(carla, token)
  expect(r1.result).toBe('booked')
  expect((await api.accept(carla, token)).result).not.toBe('booked')
})

it('pago: reduce deuda desde la vista', async () => {
  const before = (await api.myBalance(ana, ana.studentId)).debt_cents
  const ch = (await api.openCharges(sara)).find((c) => c.student_id === ana.studentId)!
  await api.registerPayment(sara, sara.uid, ana.studentId, ch.charge_id, 5000, 'cash')
  expect((await api.myBalance(ana, ana.studentId)).debt_cents).toBe(before - 5000)
})
