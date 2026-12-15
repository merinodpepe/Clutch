import { useState } from 'react'
import { Icon, dayKey, dayLbl, hour, relDay, useC, useData } from './kit'

const H0 = 8, H1 = 21 // franja visible: de 8:00 a 21:00
const HOURS = Array.from({ length: H1 - H0 + 1 }, (_, i) => H0 + i)
const mins = (x: unknown) => { const [h, m] = hour(x).split(':').map(Number); return h * 60 + m }
const pct = (m: number) => Math.min(100, Math.max(0, ((m - H0 * 60) / ((H1 - H0) * 60)) * 100))
const live = (l: any) => !String(l.status).startsWith('cancelled')
const BLOCK: Record<string, string> = {
  scheduled: 'bg-brand text-white shadow-[0_6px_16px_-6px_rgba(234,88,12,0.8)]',
  completed: 'bg-emerald-400 text-emerald-950',
  no_show: 'bg-amber-300 text-amber-950',
}

/** La carretera del día: un carril por profesor, cada práctica es un tramo ocupado. Solo lectura; la lista de debajo es la vista accesible. */
export function DayRoad({ lessons }: { lessons?: any[] }) {
  const { api, actor } = useC()
  const inst = useData(() => api.instructors(actor))
  const days = Array.from({ length: 7 }, (_, i) => new Date(Date.now() + i * 864e5))
  const count = (d: Date) => lessons?.filter((l) => dayKey(l.starts_at) === dayKey(d) && live(l)).length ?? 0
  const [pick, setPick] = useState<string | null>(null)
  const day = pick ?? dayKey(days.find((d) => count(d) > 0) ?? days[0])
  const list = lessons?.filter((l) => dayKey(l.starts_at) === day) ?? []
  const isToday = day === dayKey(new Date())
  const now = pct(mins(new Date()))
  const lanes = inst ?? []
  return (
    <section aria-label="Ocupación por profesor" className="asphalt overflow-hidden rounded-3xl text-white shadow-[0_24px_48px_-24px_rgba(28,25,23,0.6)]">
      <div className="flex flex-wrap items-center justify-between gap-4 px-6 pt-5 pb-4">
        <div><h2 className="font-road text-xl font-bold tracking-[-0.01em]">La carretera del día</h2><p className="text-[13px] text-stone-400">Cada carril es un profesor; cada tramo, una práctica.</p></div>
        <div role="group" aria-label="Día" className="flex gap-1 rounded-2xl bg-white/[0.06] p-1">
          {days.map((d) => { const k = dayKey(d); const on = k === day; const n = count(d); return (
            <button key={k} aria-pressed={on} onClick={() => setPick(k)}
              className={`flex min-h-11 min-w-14 flex-col items-center justify-center rounded-xl px-2.5 leading-tight transition-[background-color,color] duration-150 ${on ? 'bg-white text-ink' : 'text-stone-300 hover:bg-white/10 hover:text-white'}`}>
              <span className="text-[11px] font-semibold first-letter:uppercase">{relDay(d) === dayLbl(d) ? d.toLocaleDateString('es-ES', { weekday: 'short', timeZone: 'Europe/Madrid' }).replace('.', '') : relDay(d)}</span>
              <span className={`tnum font-road text-[15px] font-bold ${n ? '' : 'opacity-40'}`}>{n || '–'}</span>
            </button>) })}
        </div>
      </div>

      <div className="relative px-6 pb-6">
        {/* Regla de horas */}
        <div className="relative ml-36 h-6">
          {HOURS.map((h) => <span key={h} className="tnum absolute -translate-x-1/2 font-road text-[11px] font-semibold text-stone-500" style={{ left: `${pct(h * 60)}%` }}>{h}</span>)}
        </div>
        <div className="relative">
          {/* Rejilla de horas y línea de «ahora» sobre los carriles */}
          <div className="pointer-events-none absolute inset-y-0 right-0 left-36" aria-hidden="true">
            {HOURS.map((h) => <span key={h} className="absolute inset-y-0 w-px bg-white/[0.05]" style={{ left: `${pct(h * 60)}%` }} />)}
            {isToday && now > 0 && now < 100 && <span className="absolute -inset-y-2 z-10 w-0.5 rounded-full bg-brand" style={{ left: `${now}%` }}>
              <span className="absolute -top-5 left-1/2 -translate-x-1/2 rounded-md bg-brand px-1.5 py-0.5 text-[10px] font-bold whitespace-nowrap">Ahora {hour(new Date())}</span></span>}
          </div>
          {lanes.map((i, n) => { const mine = list.filter((l) => l.instructor_id === i.id); const veh = mine.find((l) => l.vehicle)?.vehicle; return (
            <div key={i.id} className="flex items-stretch">
              <div className="flex w-36 shrink-0 items-center gap-2.5 pr-3">
                <span className="grid size-8 place-items-center rounded-full bg-white/10 text-xs font-bold" aria-hidden="true">{i.first_name[0]}</span>
                <span className="min-w-0 leading-tight"><span className="block truncate text-sm font-semibold">{i.first_name}</span><span className="block truncate text-[11px] text-stone-400">{veh ?? `${mine.filter(live).length} prácticas`}</span></span>
              </div>
              <div className={`relative h-16 flex-1 border-white/50 ${n === 0 ? 'border-t-2' : ''} ${n === lanes.length - 1 ? 'border-b-2' : ''}`}>
                {n > 0 && <span className="lane-dash absolute inset-x-0 top-0 h-0.5" aria-hidden="true" />}
                {mine.map((l) => { const a = pct(mins(l.starts_at)), b = pct(mins(l.ends_at)); const off = !live(l); return (
                  <div key={l.id} title={`${hour(l.starts_at)}–${hour(l.ends_at)} · ${l.student}`}
                    className={`absolute inset-y-2.5 flex min-w-0 flex-col justify-center overflow-hidden rounded-lg px-2.5 leading-tight ${off ? 'border border-dashed border-white/30 text-white/50' : BLOCK[l.status] ?? 'bg-white/20'}`}
                    style={{ left: `${a}%`, width: `max(${b - a}%, 64px)` }}>
                    <span className={`tnum font-road text-[13px] font-bold ${off ? 'line-through' : ''}`}>{hour(l.starts_at)}</span>
                    <span className="truncate text-[11px] font-medium opacity-90">{off ? 'Cancelada' : l.student.split(' ')[0]}</span>
                  </div>) })}
              </div>
            </div>) })}
          {lanes.length > 0 && !list.length && <div className="absolute inset-y-0 right-0 left-36 grid place-items-center">
            <span className="flex items-center gap-2 rounded-full bg-ink/80 px-4 py-2 text-sm text-stone-300 backdrop-blur"><Icon n="sun" className="size-4" />Carretera despejada: ninguna práctica este día</span></div>}
        </div>
      </div>
    </section>)
}
