import { useEffect, useRef } from 'react'
import { ACTORS, type ActorKey } from '../data/actors'
import type { Api } from '../data/api'
import type { Row } from '../data/engine'
import { Btn, dayLbl, hour } from './kit'

export type GuideStep = 'start' | 'book' | 'balance' | 'cancel' | 'offer' | 'accept' | 'assigned' | 'check' | 'done'
export type Tour = { step: GuideStep; target?: Row; lessonId?: string; replacementId?: string }

const screens: Record<GuideStep, { actor: ActorKey; instruction: string; label?: string }> = {
  start: { actor: 'sara', instruction: 'Sigue una plaza desde la primera reserva hasta que otra alumna la ocupa.', label: 'Abrir reserva con Ana' },
  book: { actor: 'ana', instruction: 'Elige la hora con Pablo y confirma la reserva.' },
  balance: { actor: 'ana', instruction: 'Comprueba el bono de Ana. Conserva los 6 créditos tras reservar.', label: 'Ir a la agenda de Sara' },
  cancel: { actor: 'sara', instruction: 'Cancela la práctica de Ana como autoescuela y confirma.' },
  offer: { actor: 'sara', instruction: 'Ofrece la plaza a Carla mediante el aviso interno simulado.' },
  accept: { actor: 'carla', instruction: 'Abre el aviso interno simulado y acepta el hueco.' },
  assigned: { actor: 'carla', instruction: 'La próxima práctica de Carla ya figura en su portal.', label: 'Ver Mi día con Pablo' },
  check: { actor: 'pablo', instruction: 'Busca a Carla en Mi día y comprueba la hora con Pablo.', label: 'Comprobar pendientes con Sara' },
  done: { actor: 'sara', instruction: 'Carla tiene la plaza. En Agenda queda la cancelación de Ana. Comprueba los pendientes en Hoy.', label: 'Finalizar recorrido' },
}

export const guideActor = (step: GuideStep) => screens[step].actor

/** El recorrido observa las filas confirmadas por las operaciones normales de cada rol. */
export async function confirmedStep(api: Api, tour: Tour): Promise<Tour> {
  if (!tour.target || !['book', 'cancel', 'offer', 'accept'].includes(tour.step)) return tour
  const { starts_at, instructor_id, ends_at } = tour.target
  if (tour.step === 'book' || tour.step === 'cancel') {
    const lessons = await api.myLessons(ACTORS.ana, ACTORS.ana.studentId)
    if (tour.step === 'book') {
      const booked = lessons.find((l) => l.status === 'scheduled' && l.instructor_id === instructor_id && +new Date(l.starts_at) === +new Date(starts_at))
      return booked ? { ...tour, lessonId: booked.id, step: 'balance' } : tour
    }
    return lessons.some((l) => l.id === tour.lessonId && l.status === 'cancelled_by_school') ? { ...tour, step: 'offer' } : tour
  }
  if (tour.step === 'offer') {
    const offers = await api.myOffers(ACTORS.carla)
    const notified = offers.some((o) => o.recipient_status === 'notified' && o.offer_status === 'open' && o.instructor_id === instructor_id && +new Date(o.starts_at) === +new Date(starts_at))
    return notified ? { ...tour, step: 'accept' } : tour
  }
  const lessons = await api.allLessons(ACTORS.sara, new Date(starts_at).toISOString(), new Date(ends_at).toISOString())
  const active = lessons.filter((l) => l.status === 'scheduled' && l.instructor_id === instructor_id && +new Date(l.starts_at) === +new Date(starts_at))
  return active.length === 1 && active[0].student_id === ACTORS.carla.studentId && active[0].booking_source === 'waitlist'
    ? { ...tour, step: 'assigned', replacementId: active[0].id } : tour
}

export function Guide({ tour, advance, exit, checking }: { tour: Tour; advance: () => void; exit: () => void; checking: boolean }) {
  const { instruction, label } = screens[tour.step]
  const heading = useRef<HTMLHeadingElement>(null)
  useEffect(() => { heading.current?.focus({ preventScroll: true }) }, [tour.step])
  return <section aria-label="Recorrido guiado" className="demo-guide flex flex-wrap items-center gap-x-4 gap-y-2 border-b border-line bg-white px-4 py-2.5">
    <div role="status" className="min-w-52 flex-1 text-sm">
      <h2 ref={heading} tabIndex={-1} className="font-road text-base font-extrabold">Recorrido guiado{tour.target && <> · {dayLbl(tour.target.starts_at)} · {hour(tour.target.starts_at)}</>}</h2>
      <p className="mt-0.5 text-muted">{instruction}</p>
    </div>
    {label && <Btn size="sm" disabled={checking} onClick={advance}>{checking ? 'Consultando agenda…' : label}</Btn>}
    <Btn size="sm" kind="ghost" onClick={exit}>Salir del recorrido</Btn>
  </section>
}
