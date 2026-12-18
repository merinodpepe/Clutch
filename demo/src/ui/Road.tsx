import { useState } from 'react'
import { Badge, Empty, Loading, Time, dayKey, dayLong, hour, relDay, useC, useData } from './kit'

const FIRST_HOUR = 8
const LAST_HOUR = 21
const HOURS = Array.from({ length: LAST_HOUR - FIRST_HOUR + 1 }, (_, i) => FIRST_HOUR + i)
const mins = (x: unknown) => { const [h, m] = hour(x).split(':').map(Number); return h * 60 + m }
const pct = (m: number) => Math.min(100, Math.max(0, ((m - FIRST_HOUR * 60) / ((LAST_HOUR - FIRST_HOUR) * 60)) * 100))
const visible = (lesson: any) => !String(lesson.status).startsWith('cancelled')
const BLOCK: Record<string, string> = {
  scheduled: 'bg-[#ffd18e] text-[#35220c]',
  completed: 'bg-[#b8e4d2] text-[#123f34]',
  no_show: 'bg-[#eab9a8] text-[#411c12]',
}

/** La longitud de cada tramo corresponde a su duración. Debajo se desarrolla la agenda del día. */
export function DayRoad({ lessons, lessonId }: { lessons?: any[]; lessonId?: string }) {
  const { api, actor } = useC()
  const instructors = useData(() => api.instructors(actor))
  const now = new Date()
  const keys = Array.from({ length: 7 }, (_, i) => {
    const date = new Date(`${dayKey(now)}T12:00:00Z`)
    date.setUTCDate(date.getUTCDate() + i)
    return date
  })
  const today = keys[0]
  const count = (d: Date) => lessons?.filter((l) => dayKey(l.starts_at) === dayKey(d) && visible(l)).length ?? 0
  const [picked, setPicked] = useState<string>()
  const focused = lessons?.find((l) => l.id === lessonId) ??
    lessons?.find((l) => l.status === 'scheduled' && new Date(l.starts_at) > now)
  const day = keys.find((d) => dayKey(d) === (picked ?? (focused && dayKey(focused.starts_at)))) ?? today
  const list = lessons?.filter((l) => dayKey(l.starts_at) === dayKey(day) && visible(l)) ?? []
  const current = dayKey(day) === dayKey(today) ? pct(mins(now)) : -1

  return (
    <section aria-labelledby="road-title" className="day-road min-w-0 overflow-hidden rounded-2xl border border-line bg-white">
      <div className="day-road-board asphalt px-4 pb-5 pt-4 text-white sm:px-5">
        <h2 id="road-title" className="font-road text-2xl leading-tight font-bold">Ocupación por profesor</h2>
        <div role="group" aria-label="Día de la agenda" className="day-road-selector mt-3 grid grid-cols-7 gap-1">
          {keys.map((d) => {
            const key = dayKey(d)
            const selected = key === dayKey(day)
            const n = count(d)
            return <button key={key} aria-pressed={selected} aria-label={`${dayLong(d)}, ${n} ${n === 1 ? 'práctica' : 'prácticas'}`} onClick={() => setPicked(key)}
              className={`min-h-12 min-w-0 rounded-lg border px-1 text-center leading-tight ${selected ? 'border-white bg-white text-ink' : 'border-white/20 text-white hover:bg-white/10'}`}>
              <span className="block text-[11px] font-medium capitalize">{d.toLocaleDateString('es-ES', { weekday: 'short', timeZone: 'Europe/Madrid' })}</span>
              <span className="tnum block font-road text-base font-bold">{d.getUTCDate()}</span>
            </button>
          })}
        </div>
        {!instructors || !lessons ? <div className="mt-5 text-sm" role="status">Cargando ocupación…</div> : <div className="day-road-tracks mt-5" aria-hidden="true">
          <div className="relative ml-[66px] mr-2 h-6 sm:ml-[90px]">
            {HOURS.map((h) => <span key={h} className={`tnum absolute -translate-x-1/2 font-road text-[11px] text-[#c0d0cc] ${h % 2 !== 0 && h !== LAST_HOUR ? 'hidden lg:inline' : ''}`} style={{ left: `${pct(h * 60)}%` }}>{h}</span>)}
          </div>
          <div className="relative mr-2">
            {instructors.map((instructor) => {
              const owned = list.filter((l) => l.instructor_id === instructor.id)
              return <div key={instructor.id} className="flex items-center">
                <div className="w-[66px] shrink-0 pr-2 font-road text-[13px] font-bold sm:w-[90px]">{instructor.first_name}</div>
                <div className="relative h-12 flex-1 border-t border-white/40 last:border-r last:border-white/10">
                  {HOURS.map((h) => <span key={h} className="absolute inset-y-0 w-px bg-white/10" style={{ left: `${pct(h * 60)}%` }} />)}
                  {owned.map((l) => {
                    const start = pct(mins(l.starts_at))
                    const end = pct(mins(l.ends_at))
                    if (end <= start) return null
                    return <div key={l.id} title={`${hour(l.starts_at)}–${hour(l.ends_at)} · ${l.student}`} style={{ left: `${start}%`, width: `${end - start}%` }}
                      className={`absolute inset-y-2 grid items-center overflow-hidden rounded-[3px] text-center ${BLOCK[l.status] ?? 'bg-white/25'}`}>
                      <span className="truncate px-0.5 font-road text-[11px] font-extrabold">{hour(l.starts_at)}</span>
                    </div>
                  })}
                </div>
              </div>
            })}
            {current > 0 && current < 100 && <div className="pointer-events-none absolute inset-y-0 right-0 left-[66px] sm:left-[90px]"><span title={`Ahora, ${hour(now)}`} className="absolute inset-y-0 z-10 w-0.5 bg-[#ff9759]" style={{ left: `${current}%` }} /></div>}
          </div>
        </div>}
      </div>
      <div className="p-4 sm:px-5">
        <h3 className="flex flex-wrap items-baseline justify-between gap-2 font-road text-lg font-bold first-letter:uppercase"><span className="first-letter:uppercase">{relDay(day)}</span><span className="font-sans text-xs font-medium text-muted">{list.length} {list.length === 1 ? 'práctica' : 'prácticas'}</span></h3>
        {!lessons ? <Loading rows={2} /> : !list.length ? <Empty icon="calendar" t="No hay prácticas para este día." /> : <ul className="mt-1 divide-y divide-line">
          {list.map((lesson) => <li key={lesson.id} className="flex flex-wrap items-center gap-x-3 gap-y-1 py-2.5">
            <Time at={lesson.starts_at} className="w-12 shrink-0 text-lg" />
            <span className="min-w-24 flex-1 text-sm font-semibold">{lesson.student}<span className="block text-xs font-normal text-muted">{lesson.instructor}{lesson.vehicle ? ` · ${lesson.vehicle}` : ''}</span></span>
            <Badge s={lesson.status} />
          </li>)}
        </ul>}
      </div>
    </section>
  )
}
