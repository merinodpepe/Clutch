// Escenario de escritorio, aplicado únicamente después del seed compartido.
export const DEMO_CLOSABLE_LESSON_ID = 'f2000000-0000-4000-8000-000000000011'
const MADRID = 'Europe/Madrid'

// El próximo martes o jueves a partir de mañana. Incluso al arrancar de madrugada,
// queda más de un día para confirmar y se conserva la franja local en verano e invierno.
const commercialDay = `(
  select min((now() at time zone '${MADRID}')::date + offset_days)
  from generate_series(1, 7) as days(offset_days)
  where extract(isodow from (now() at time zone '${MADRID}')::date + offset_days) in (2, 4)
)`
// La sesión conserva la fecha de arranque aunque la demo cruza medianoche.
export const commercialStart = "current_setting('clutch_demo.commercial_start')::timestamptz"

export const demoFixture = `
select set_config('clutch_demo.commercial_start',
                  ((${commercialDay} + time '16:00') at time zone '${MADRID}')::text, false);

-- Ana puede cerrarla desde Mi día en cualquier hora de arranque. Sigue programada
-- hasta el cierre por Pablo, así que todavía no ha consumido su crédito.
insert into lessons (id, student_id, instructor_id, vehicle_id, pack_id, starts_at, ends_at,
                     pickup_location, booking_source, booked_by_profile_id)
values ('${DEMO_CLOSABLE_LESSON_ID}', 'c0000000-0000-4000-8000-000000000001',
        'b0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001',
        'f1000000-0000-4000-8000-000000000001', now() - interval '90 minutes',
        now() - interval '45 minutes', 'Entrada de la autoescuela', 'secretaria',
        'a0000000-0000-4000-8000-000000000002');

-- Agenda del día comercial. Cancelar la mañana de Beto permite mostrar el caso
-- sin candidato compatible, mientras el tramo de Ana a las 16:00 empieza libre.
update lessons set
  starts_at = (${commercialDay} + time '10:30') at time zone '${MADRID}',
  ends_at = (${commercialDay} + time '11:15') at time zone '${MADRID}',
  pickup_location = 'Entrada de la autoescuela'
where id = 'f2000000-0000-4000-8000-000000000010';

insert into lessons (id, student_id, instructor_id, vehicle_id, starts_at, ends_at,
                     pickup_location, booking_source, booked_by_profile_id)
values ('f2000000-0000-4000-8000-000000000012', 'c0000000-0000-4000-8000-000000000004',
        'b0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001',
        (${commercialDay} + time '17:30') at time zone '${MADRID}',
        (${commercialDay} + time '18:15') at time zone '${MADRID}',
        'Entrada de la autoescuela', 'secretaria', 'a0000000-0000-4000-8000-000000000002');

-- Dani espera una práctica de mañana con Pablo. Es el primero de la cola,
-- pero en el recorrido comercial solo encaja Carla. Con Paula tampoco encaja.
insert into waitlist_entries
  (id, student_id, preferred_instructor_id, preferred_time_ranges, created_at)
values ('f4000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000004',
        'b0000000-0000-4000-8000-000000000001',
        '[{"start":"09:00","end":"13:00"}]', now() - interval '1 day');
`

export function bookingWindow(now = Date.now()) {
  const minute = 60_000
  const quarter = 15 * minute
  const first = Math.ceil((now + 5 * minute) / quarter) * quarter
  return {
    from: new Date(first).toISOString(),
    to: new Date(now + 10 * 24 * 60 * minute).toISOString(),
  }
}
