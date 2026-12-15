import { useState } from 'react'
import { Btn, Card, Empty, dayKey, dayLbl, hour, iso, useAct, useC, useData } from './kit'

/** Hueco → reserva. Disponibilidad y reglas salen de get_available_slots / book_lesson. */
export function SlotPicker({ studentId, title = 'Reservar práctica' }: { studentId: string; title?: string }) {
  const { api, actor } = useC()
  const act = useAct()
  const [inst, setInst] = useState<string | null>(null)
  const instructors = useData(() => api.instructors(actor))
  const slots = useData(() => api.slots(actor, new Date().toISOString(), new Date(Date.now() + 10 * 864e5).toISOString(), studentId, inst), [studentId, inst])
  const byDay = new Map<string, any[]>()
  slots?.forEach((s) => { const k = dayKey(s.starts_at); byDay.set(k, [...(byDay.get(k) ?? []), s]) })
  const name = (id: string) => instructors?.find((i) => i.id === id)?.first_name ?? ''
  return (
    <Card title={title}>
      <div className="mb-3 flex gap-2">
        <Btn kind={inst ? 'ghost' : 'primary'} onClick={() => setInst(null)}>Todos</Btn>
        {instructors?.map((i) => <Btn key={i.id} kind={inst === i.id ? 'primary' : 'ghost'} onClick={() => setInst(i.id)}>{i.first_name}</Btn>)}
      </div>
      {!slots ? <Empty t="Cargando huecos…" /> : byDay.size === 0 ? <Empty t="No hay huecos en los próximos días." /> :
        [...byDay.entries()].slice(0, 5).map(([k, list]) => (
          <div key={k} className="mb-3">
            <div className="mb-1 text-xs font-semibold capitalize text-stone-500">{dayLbl(list[0].starts_at)}</div>
            <div className="flex flex-wrap gap-1.5">
              {list.slice(0, 12).map((s) => (
                <button key={s.instructor_id + iso(s.starts_at)} title={name(s.instructor_id)}
                  onClick={() => act(() => api.book(actor, studentId, s.instructor_id, iso(s.starts_at)), `Práctica reservada: ${dayLbl(s.starts_at)} ${hour(s.starts_at)}`)}
                  className="rounded-md border border-stone-300 bg-white px-2 py-1 text-xs hover:border-brand hover:bg-orange-50">
                  {hour(s.starts_at)} <span className="text-stone-400">· {name(s.instructor_id)}</span>
                </button>))}
            </div>
          </div>))}
      <p className="mt-2 text-xs text-stone-400">Reservar no descuenta crédito: se consume al cerrar la clase.</p>
    </Card>
  )
}
