import { describe, it, expect, beforeAll } from 'vitest'
import fs from 'node:fs'
import { boot, run, BusinessError, type Row } from './engine'
import { ACTORS, SERVICE } from './actors'
import type { PGlite } from '@electric-sql/pglite'

const R = new URL('../../../supabase/', import.meta.url).pathname
let db: PGlite
const ana = ACTORS.ana, sara = ACTORS.sara, pablo = ACTORS.pablo, carla = ACTORS.carla
const remaining = async () => (await run(db, ana, (q) => q(`select lessons_remaining::int r, lessons_reserved::int s from v_pack_usage`)))[0] as Row

beforeAll(async () => {
  db = await boot({
    stub: fs.readFileSync(R + 'tests/support/00_supabase_stub.sql', 'utf8'),
    migrations: fs.readdirSync(R + 'migrations').sort().map((f) => fs.readFileSync(R + 'migrations/' + f, 'utf8')),
    seed: fs.readFileSync(R + 'seed.sql', 'utf8'),
  })
})

describe('reglas de negocio vía RPC reales', () => {
  let lessonId: string, slot: Row
  it('Ana ve huecos y reservar NO descuenta crédito', async () => {
    const before = await remaining()
    const start = new Date(Date.now() + 86400000 * 2).toISOString().slice(0, 10)
    const end = new Date(Date.now() + 86400000 * 9).toISOString().slice(0, 10)
    const slots = await run(db, ana, (q) => q(`select * from get_available_slots($1::date::timestamptz,$2::date::timestamptz)`, [start, end]))
    expect(slots.length).toBeGreaterThan(0)
    slot = slots[0]
    lessonId = (await run(db, ana, (q) => q(`select book_lesson($1,$2,$3) id`, [ACTORS.ana.studentId, slot.instructor_id, slot.starts_at])))[0].id
    const after = await remaining()
    expect(after.r).toBe(before.r)
    expect(after.s).toBe(before.s + 1)
  })
  it('reservar el mismo hueco otra vez da CL001', async () => {
    await expect(run(db, ana, (q) => q(`select book_lesson($1,$2,$3)`, [ana.studentId, slot.instructor_id, slot.starts_at])))
      .rejects.toBeInstanceOf(BusinessError)
  })
  it('cancelar con antelación no consume crédito', async () => {
    const consumed = (await run(db, ana, (q) => q(`select cancel_lesson($1) c`, [lessonId])))[0].c
    expect(consumed).toBe(false)
  })
  it('el profesor no puede cerrar una práctica futura (CL001)', async () => {
    await expect(run(db, pablo, (q) => q(`select close_lesson($1,'completed')`, ['f2000000-0000-4000-8000-000000000010'])))
      .rejects.toThrow()
  })
  it('deuda de Ana sale de la vista (28000-10000)', async () => {
    const r = await run(db, ana, (q) => q(`select debt_cents::int d from v_student_balance`))
    expect(r[0].d).toBe(18000)
  })
  it('lista de espera: token de un solo uso, hash en BD y nunca en claro', async () => {
    const offer = await run(db, sara, (q) => q(`insert into waitlist_offers(instructor_id,vehicle_id,starts_at,ends_at,expires_at,created_by_profile_id)
      values ($1,$2, date_trunc('day',now())+interval '3 days 17 hours', date_trunc('day',now())+interval '3 days 17 hours 45 minutes', now()+interval '1 day',$3) returning id`,
      [pablo.instructorId, 'd0000000-0000-4000-8000-000000000001', sara.uid]))
    const token = (await run(db, sara, (q) => q(`select create_waitlist_offer_recipient($1,$2) t`, [offer[0].id, 'f4000000-0000-4000-8000-000000000001'])))[0].t as string
    expect(token.length).toBeGreaterThanOrEqual(32)
    const stored = await run(db, SERVICE, (q) => q(`select token_hash from waitlist_offer_recipients`))
    expect(JSON.stringify(stored)).not.toContain(token)
    const first = (await run(db, carla, (q) => q(`select * from accept_waitlist_offer($1)`, [token])))[0]
    expect(first.result).toBe('booked')
    const second = (await run(db, carla, (q) => q(`select * from accept_waitlist_offer($1)`, [token])))[0]
    expect(second.result).not.toBe('booked')
  })
})
