import { useState } from 'react'
import type { Row as SlotRow } from '../data/engine'
import { bookingWindow } from '../data/scenario'
import { Btn, Card, Empty, Icon, Loading, dayKey, dayLong, hour, iso, relDay, useAct, useC, useData } from './kit'

/** Hueco → reserva. Disponibilidad y reglas salen de get_available_slots / book_lesson. Dos pasos: elegir y confirmar. */
export function SlotPicker({ studentId, title = 'Reservar práctica', guided = false }: { studentId: string; title?: string; guided?: boolean }) {
  const { api, actor } = useC()
  const act = useAct()
  const [inst, setInst] = useState<string | null>(null)
  const [pick, setPick] = useState<SlotRow | null>(null)
  const instructors = useData(() => api.instructors(actor))
  const [refresh, setRefresh] = useState(0)
  const [extraDays, setExtraDays] = useState(false)
  const [expanded, setExpanded] = useState<string[]>([])
  const [booking, setBooking] = useState(false)
  const slots = useData(async () => {
    if (guided) {
      const slot = await api.demoSlot(actor, studentId)
      return slot ? [slot] : []
    }
    const { from, to } = bookingWindow()
    return api.slots(actor, from, to, studentId, inst)
  }, [studentId, inst, guided, refresh])
  const byDay = new Map<string, SlotRow[]>()
  ;[...(slots ?? [])].sort((a, b) => +new Date(a.starts_at) - +new Date(b.starts_at))
    .forEach((s) => { const k = dayKey(s.starts_at); byDay.set(k, [...(byDay.get(k) ?? []), s]) })
  const name = (id: string) => instructors?.find((i) => i.id === id)?.first_name ?? ''
  const same = (s: SlotRow) => pick !== null && s.instructor_id === pick.instructor_id && iso(s.starts_at) === iso(pick.starts_at)
  const filter = (id: string | null) => { setInst(id); setPick(null); setExtraDays(false); setExpanded([]) }
  const book = async (slot: SlotRow) => {
    setBooking(true)
    const ok = await act(() => api.book(actor, studentId, slot.instructor_id, iso(slot.starts_at)),
      `Práctica reservada: ${relDay(slot.starts_at).toLowerCase()} a las ${hour(slot.starts_at)}`)
    setBooking(false)
    setPick(null)
    if (!ok) setRefresh((n) => n + 1)
  }

  return (
    <Card title={title} hint="Elige una hora y confírmala abajo.">
      {!guided && <div role="group" aria-label="Profesor" className="mb-5 flex gap-1 rounded-xl bg-stone-100 p-1">
        {[[null, 'Todos'] as const, ...(instructors?.map((i) => [i.id, i.first_name] as const) ?? [])].map(([id, l]) => (
          <button key={id ?? 'all'} aria-pressed={inst === id} onClick={() => filter(id)}
            className={`min-h-11 flex-1 rounded-lg text-sm font-semibold transition-[background-color,color,box-shadow] duration-150 ${inst === id ? 'bg-white text-ink shadow-[0_1px_3px_rgba(28,25,23,0.12)]' : 'text-muted hover:text-ink'}`}>{l}</button>))}
      </div>}
      {!slots ? <Loading /> : byDay.size === 0 ? <Empty icon="calendar" t={guided ? "La hora del recorrido ya está ocupada. Puedes salir del recorrido o reiniciarlo." : "No quedan huecos en los próximos 10 días. Puedes apuntarte a la lista de espera."} /> :
        [...byDay.entries()].slice(0, extraDays ? undefined : 5).map(([k, list]) => (
          <fieldset key={k} className="mb-5 last:mb-0">
            <legend className="mb-2 flex items-baseline gap-2 text-sm"><span className="font-semibold first-letter:uppercase">{relDay(list[0].starts_at)}</span><span className="text-xs text-muted">{list.length} {list.length === 1 ? 'hueco' : 'huecos'}</span></legend>
            <div className="grid grid-cols-3 gap-2">
              {list.slice(0, expanded.includes(k) ? undefined : 12).map((s) => { const on = same(s); return (
                <button key={s.instructor_id + iso(s.starts_at)} aria-pressed={on} onClick={() => setPick(on ? null : s)}
                  aria-label={`${dayLong(s.starts_at)}, ${hour(s.starts_at)}, con ${name(s.instructor_id)}`}
                  className={`flex min-h-12 flex-col items-center justify-center rounded-xl border leading-tight transition-[background-color,border-color,color,transform] duration-150 active:scale-[0.97] ${on ? 'border-brand-dark bg-brand-dark text-white' : 'border-line bg-white hover:border-brand hover:bg-brand-wash'}`}>
                  <span className="tnum font-road text-[15px] font-bold">{hour(s.starts_at)}</span>
                  {!inst && <span className={`text-[11px] ${on ? 'text-white/80' : 'text-muted'}`}>{name(s.instructor_id)}</span>}
                </button>) })}
            </div>
            {list.length > 12 && <Btn kind="quiet" size="sm" className="mt-2" aria-expanded={expanded.includes(k)}
              onClick={() => setExpanded((days) => days.includes(k) ? days.filter((day) => day !== k) : [...days, k])}>
              {expanded.includes(k) ? 'Ocultar horas adicionales' : `Ver ${list.length - 12} huecos más`} · {relDay(list[0].starts_at)}
            </Btn>}
          </fieldset>))}
      {byDay.size > 5 && <Btn kind="ghost" aria-expanded={extraDays} onClick={() => setExtraDays(!extraDays)}>{extraDays ? 'Ver menos días' : 'Ver más días'}</Btn>}
      <p className="mt-4 text-xs text-pretty text-muted">Reservar mantiene tu saldo de créditos.</p>
      {pick && <div className="reveal sticky bottom-0 -mx-5 -mb-5 mt-5 rounded-b-2xl border-t border-line bg-white/95 px-5 pt-4 pb-5 backdrop-blur">
        <div className="mb-3 flex items-center gap-3">
          <span className="grid size-11 shrink-0 place-items-center rounded-xl bg-brand-wash text-brand-dark"><Icon n="calendar" /></span>
          <div className="min-w-0"><div className="font-semibold first-letter:uppercase">{dayLong(pick.starts_at)}</div><div className="text-sm text-muted"><span className="tnum">{hour(pick.starts_at)}</span> con {name(pick.instructor_id)}</div></div>
        </div>
        <div className="flex gap-2">
          <Btn size="lg" className="flex-1" icon="check" aria-label={`Reservar ${dayLong(pick.starts_at)} a las ${hour(pick.starts_at)}`} disabled={booking} onClick={() => void book(pick)}>Reservar</Btn>
          <Btn size="lg" kind="ghost" disabled={booking} onClick={() => setPick(null)}>Cambiar</Btn>
        </div>
      </div>}
    </Card>
  )
}
