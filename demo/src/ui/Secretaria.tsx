import { useState } from 'react'
import { Progress, Pagos } from './Alumno'
import { SlotPicker } from './Slots'
import { DayRoad } from './Road'
import { Badge, Btn, Card, Empty, Icon, Loading, Row, Time, dayKey, dayLong, eur, hour, iso, relDay, useAct, useC, useData, CONCEPT, type IconName } from './kit'
import { ACTORS } from '../data/actors'
import './glass.css'

type Tab = 'panel' | 'agenda' | 'espera' | 'pagos' | 'alumnos'
const WI_DAYS = ['', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo']
const NAV: [Tab, string, IconName][] = [['panel', 'Hoy', 'sun'], ['agenda', 'Agenda', 'calendar'], ['espera', 'Lista de espera', 'queue'], ['pagos', 'Pagos', 'wallet'], ['alumnos', 'Alumnos', 'users']]

type LessonRow = Record<string, any>

function Lesson({ lesson, cancel, selected, focused, onCancel, onKeep, onConfirm }: {
  lesson: LessonRow; cancel?: boolean; selected: boolean; focused: boolean
  onCancel: () => void; onKeep: () => void; onConfirm: () => void
}) {
  const l = lesson
  return <div className={`border-b border-line py-3 last:border-0 ${focused ? 'rounded-xl border-0 bg-brand-wash px-3' : ''}`}>
    <div className="flex flex-wrap items-center gap-x-3 gap-y-2">
      <Time at={l.starts_at} className={`w-14 shrink-0 text-xl ${l.status.startsWith('cancelled') ? 'text-muted line-through' : ''}`} />
      <div className="min-w-[7rem] flex-1"><div className="text-sm font-semibold">{l.student}</div>
        <div className="text-xs text-muted">con {l.instructor}{l.vehicle ? ` · ${l.vehicle}` : ''}</div>
      </div>
      <Badge s={l.status} />
      {cancel && l.status === 'scheduled' && new Date(l.starts_at) > new Date() && !selected && <Btn kind="danger" size="sm" onClick={onCancel}>Cancelar<span className="sr-only"> práctica de {l.student}</span></Btn>}
    </div>
    {selected && <div className="reveal mt-3 rounded-xl bg-red-50 p-3 text-sm text-red-900">
      <p>¿Cancelar la práctica de <b>{l.student}</b>? Podrás ofrecer el hueco a la lista de espera.</p>
      <div className="mt-2 flex flex-wrap gap-2"><Btn kind="danger" size="sm" onClick={onConfirm}>Sí, cancelar</Btn><Btn kind="ghost" size="sm" onClick={onKeep}>Mantener</Btn></div>
    </div>}
  </div>
}

export function SecretariaApp({ initialTab = 'panel', highlightLessonId }: { initialTab?: Tab; highlightLessonId?: string }) {
  const { api, actor, send } = useC()
  const act = useAct()
  const [tab, setTab] = useState<Tab>(initialTab)
  const [glass, setGlass] = useState(false)
  const [sel, setSel] = useState<string>(ACTORS.ana.studentId)
  const [confirm, setConfirm] = useState<string>()
  const today = dayKey(new Date())
  // El rango abarca el historial reciente y las prácticas de las próximas dos semanas.
  const dayStart = Date.parse(`${today}T00:00:00Z`)
  const from = new Date(dayStart - 2 * 864e5).toISOString()
  const to = new Date(dayStart + 14 * 864e5).toISOString()
  const lessons = useData(() => api.allLessons(actor, from, to), [from, to])
  const released = useData(() => api.releasedSlots(actor, from, to), [from, to])
  const students = useData(() => api.students(actor))
  const charges = useData(() => api.openCharges(actor))
  const wait = useData(() => api.waitlist(actor))
  const debt = students?.reduce((a, s) => a + Number(s.debt_cents), 0) ?? 0

  const offer = async (slot: LessonRow) => {
    const startsAt = iso(slot.starts_at)
    const token = await api.offerSlot(actor, actor.uid, slot.candidate_id, slot.instructor_id, slot.vehicle_id, startsAt, iso(slot.ends_at))
    send({ to: slot.candidate_student_id, token, startsAt, instructorId: slot.instructor_id,
      text: `Hola, ${slot.candidate_name.split(' ')[0]}. Hay una plaza el ${dayLong(startsAt)} a las ${hour(startsAt)} con ${slot.instructor.split(' ')[0]}.` })
  }

  const pending = released?.filter((l) => ['available', 'offered'].includes(l.released_state)) ?? []
  const actionable = pending.filter((l) => l.released_state === 'available' && l.candidate_id)
  const active = pending.filter((l) => l.released_state === 'offered')
  const waiting = wait?.filter((w) => w.status === 'waiting') ?? []
  const upcoming = lessons?.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) > new Date()) ?? []
  const history = lessons?.filter((l) => !upcoming.includes(l)) ?? []
  const priority = upcoming.find((l) => l.id === highlightLessonId)
  const mainUpcoming = priority ? [priority, ...upcoming.filter((l) => l !== priority)] : upcoming
  const completedOffers = released?.filter((l) => l.released_state === 'occupied' && l.offer_status === 'filled') ?? []
  const covered = completedOffers.at(-1)
  const replacement = covered && lessons?.find((l) => l.id === covered.occupying_lesson_id)
  const row = (l: LessonRow, cancel = false) => <Lesson key={l.id} lesson={l} cancel={cancel} focused={l.id === highlightLessonId} selected={confirm === l.id}
    onCancel={() => setConfirm(l.id)} onKeep={() => setConfirm(undefined)}
    onConfirm={async () => { if (await act(() => api.cancel(actor, l.id, 'Cancelada por la escuela'), 'Práctica cancelada')) setConfirm(undefined) }} />
  const navTo = (value: Tab) => { setTab(value); setConfirm(undefined) }

  return (
    <div className="office-frame flex h-full min-w-0 flex-col" data-office-view={tab === 'panel' && glass ? 'glass' : undefined}>
      <nav aria-label="Secciones de Secretaría" className="office-nav shrink-0 px-3 sm:px-6">
        <div className="office-content flex flex-wrap items-center gap-1 py-1.5">
          {NAV.map(([k, label, icon]) => <button key={k} onClick={() => navTo(k)} aria-current={tab === k ? 'page' : undefined}
            className="inline-flex min-h-11 items-center gap-2 rounded-lg px-2 text-sm font-semibold hover:bg-white/70 sm:px-3">
            <Icon n={icon} className="size-[18px] shrink-0" />{label}
          </button>)}
          <span className="ml-auto hidden pr-1 text-[13px] font-semibold text-muted lg:inline">Autoescuela Demo</span>
        </div>
      </nav>
      <main className="min-w-0 flex-1 overflow-y-auto">
        <div className="office-content space-y-4 p-3 sm:p-5 lg:px-7">
        {tab === 'panel' && <>
          <header className="office-panel-heading flex flex-wrap items-end justify-between gap-3">
            <div><p className="mb-1 text-sm font-semibold text-muted first-letter:uppercase">{dayLong(new Date())}</p>
              <h1 className="office-title font-road font-extrabold">Agenda de prácticas</h1></div>
            <div className="flex flex-wrap items-center gap-2">
              <Btn kind="ghost" className="office-glass-toggle" aria-pressed={glass} onClick={() => setGlass((active) => !active)}>Vista glass</Btn>
              <Btn kind="ghost" icon="calendar" onClick={() => navTo('agenda')}>Abrir agenda</Btn>
            </div>
          </header>
          <div className="office-panel-grid">
            <DayRoad lessons={lessons} lessonId={highlightLessonId ?? replacement?.id} />
            <Card title="Huecos y avisos" className="office-recovery">
              {!released ? <Loading rows={2} /> : <div className="space-y-3">
                {replacement && <div key={replacement.id} className="office-coverage rounded-lg bg-emerald-50 p-3 text-emerald-950">
                  <p className="flex items-center gap-1.5 text-xs font-semibold"><Icon n="check" className="size-4" />Hueco cubierto</p>
                  <Time at={replacement.starts_at} className="mt-1 block text-3xl leading-none" />
                  <p className="mt-1 text-sm font-semibold">{replacement.student}</p>
                  <p className="text-xs first-letter:uppercase">{relDay(replacement.starts_at)} · {replacement.instructor}</p>
                </div>}
                {pending.length > 0 ? <div>
                  <div className="tnum font-road text-4xl leading-none font-extrabold">{pending.length}</div>
                  <p className="text-sm font-semibold">{pending.length === 1 ? 'hueco por cubrir' : 'huecos por cubrir'}</p>
                  <p className="mt-1 text-xs text-muted">{actionable.length} listos para ofrecer · {active.length} con aviso</p>
                </div> : <p className="text-sm text-muted">Ningún hueco pendiente de cubrir.</p>}
                <Btn kind="ghost" icon="arrow" className="w-full" onClick={() => navTo('espera')}>Ver lista de espera</Btn>
              </div>}
              {charges?.length ? <div className="mt-4 border-t border-line pt-3">
                <button onClick={() => navTo('pagos')} className="flex min-h-11 w-full flex-wrap items-center justify-between gap-1 text-left text-sm font-semibold"><span>Cobros pendientes</span><span className="tnum">{eur(debt)}</span></button>
              </div> : null}
            </Card>
          </div>
        </>}
        {tab === 'agenda' && <>
          <header><h1 className="office-title font-road font-extrabold">Agenda</h1></header>
          <div className="office-detail-grid">
            <div className="min-w-0 space-y-4">
              <Card title="Próximas prácticas">{!lessons ? <Loading /> : !upcoming.length ? <Empty icon="calendar" t="No hay prácticas programadas." /> : mainUpcoming.map((l) =>
                <div key={l.id}>
                  <p className="border-t border-line pt-2 text-xs font-semibold text-muted first-letter:uppercase first:border-t-0">{dayLong(l.starts_at)}</p>
                  {row(l, true)}
                </div>)}</Card>
              <Card title="Historial y cancelaciones">{!lessons ? <Loading /> : !history.length ? <Empty icon="calendar" t="Todavía no hay prácticas anteriores ni cancelaciones." /> : history.map((l) =>
                <div key={l.id}><p className="mt-2 text-xs font-semibold text-muted first-letter:uppercase">{dayLong(l.starts_at)}</p>{row(l)}</div>)}</Card>
            </div>
            <div className="min-w-0 space-y-3">
              <label className="block text-[13px] font-semibold text-muted">Reservar para
                <select value={sel} onChange={(e) => setSel(e.target.value)} className="mt-1.5 block min-h-11 w-full rounded-xl border border-line bg-white px-3 text-sm font-medium text-ink">{students?.map((s) => <option key={s.id} value={s.id}>{s.first_name} {s.last_name}</option>)}</select></label>
              <SlotPicker key={sel} studentId={sel} title="Elegir hueco" />
            </div>
          </div></>}
        {tab === 'espera' && <>
          <h1 className="office-title font-road font-extrabold">Lista de espera</h1>
          <div className="office-detail-grid">
            <Card title="Huecos pendientes" className="office-recovery">
              {!released ? <Loading /> : !pending.length ? <Empty icon="calendar" t="Ningún hueco pendiente de cubrir."><Btn kind="ghost" size="sm" onClick={() => navTo('agenda')}>Ir a Agenda</Btn></Empty> : pending.map((l) =>
                <div key={l.id} className={`border-b border-line py-3 last:border-0 ${highlightLessonId === l.id ? 'rounded-xl bg-brand-wash px-3' : ''}`}>
                  <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
                    <Time at={l.starts_at} className="w-16 shrink-0 text-2xl" />
                    <div className="min-w-20 flex-1"><div className="text-sm font-semibold first-letter:uppercase">{dayLong(l.starts_at)}</div><div className="text-xs text-muted">con {l.instructor}</div></div>
                    {l.released_state === 'offered' && <Badge s="offered" />}
                  </div>
                  {l.released_state === 'offered' ? <p className="mt-2 text-sm text-muted">Esperando respuesta al aviso interno simulado.</p> : l.candidate_id
                    ? <div className="mt-3 flex flex-wrap items-center justify-between gap-2"><span className="text-sm text-muted">Compatible: <b className="text-ink">{l.candidate_name}</b></span>
                        <Btn onClick={() => act(() => offer(l), 'Aviso interno simulado enviado')}>Ofrecer a {l.candidate_name.split(' ')[0]}</Btn></div>
                    : <p className="mt-2 text-sm text-muted">Nadie en espera es compatible con esta hora.</p>}
                </div>)}
            </Card>
            <div className="min-w-0 space-y-4">
              <Card title="Alumnos en espera">
                {!wait ? <Loading /> : !wait.length ? <Empty icon="queue" t="Nadie en espera." /> : wait.map((w) =>
                  <Row key={w.id}><div className="min-w-20 flex-1"><p className="text-sm font-semibold">{w.student}</p>
                    <p className="text-xs text-muted">{w.preferred_weekdays?.length ? w.preferred_weekdays.map((d: number) => WI_DAYS[d]).join(', ') : 'Cualquier día'}
                      {Array.isArray(w.preferred_time_ranges) && w.preferred_time_ranges.map((r: {start: string; end: string}) => ` · ${r.start.slice(0, 5)}–${r.end.slice(0, 5)}`)}</p></div><Badge s={w.status} /></Row>)}
                {waiting.length > 0 && <p className="mt-2 text-xs text-muted">La oferta respeta las preferencias y la disponibilidad de cada alumno.</p>}
              </Card>
              {replacement && <Card title="Última plaza cubierta">
                <Row><Time at={replacement.starts_at} className="text-2xl" /><div className="text-sm font-semibold">{replacement.student}<p className="text-xs font-normal text-muted first-letter:uppercase">{dayLong(replacement.starts_at)} · {replacement.instructor}</p></div></Row>
              </Card>}
            </div>
          </div></>}
        {tab === 'pagos' && <>
          <div className="flex items-end justify-between"><h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Pagos</h1>
            {charges?.length ? <p className="text-sm text-muted">Por cobrar <span className="tnum ml-1 font-road text-xl font-extrabold text-ink">{eur(debt)}</span></p> : null}</div>
          <Card title="Cobros pendientes">{!charges ? <Loading /> : !charges.length ? <Empty icon="check" t="Todo cobrado. No queda nada pendiente." /> : charges.map((c) => (
            <Row key={c.charge_id}>
              <div className="min-w-0 flex-1"><div className="text-sm"><b className="font-semibold">{c.student}</b> · {CONCEPT[c.concept] ?? c.concept}</div><div className="tnum text-xs text-muted">Pagado {eur(c.paid_cents)} de {eur(c.amount_cents)}</div></div>
              <Badge s={c.status} /><span className="tnum min-w-20 text-right font-road text-lg font-bold">{eur(c.pending_cents)}</span>
              <Btn kind="ghost" size="sm" icon="wallet" onClick={() => act(() => api.registerPayment(actor, actor.uid, c.student_id, c.charge_id, Math.min(5000, Number(c.pending_cents)), 'cash'), 'Cobro ficticio registrado')}>Registrar cobro ficticio</Btn></Row>))}</Card></>}
        {tab === 'alumnos' && <>
          <h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Alumnos</h1>
          <div className="office-detail-grid">
            <Card title={`${students?.length ?? ''} alumnos`}>{!students ? <Loading /> : <div className="-mx-2 space-y-0.5">{students.map((s) => { const on = sel === s.id; const owes = Number(s.debt_cents) > 0; return (
              <button key={s.id} onClick={() => setSel(s.id)} aria-pressed={on} className={`flex min-h-14 w-full items-center gap-3 rounded-xl px-2 text-left transition-colors duration-150 ${on ? 'bg-brand-wash' : 'hover:bg-stone-50'}`}>
                <span className={`grid size-9 shrink-0 place-items-center rounded-full text-sm font-bold ${on ? 'bg-brand-dark text-white' : 'bg-stone-100 text-stone-600'}`} aria-hidden="true">{s.first_name[0]}</span>
                <span className="min-w-0 flex-1"><span className="block truncate text-sm font-semibold">{s.first_name} {s.last_name}</span><span className="block text-xs text-muted">{s.lessons_remaining != null ? `${s.lessons_remaining} clases restantes` : 'Sin bono'}</span></span>
                <span className={`tnum text-sm font-semibold ${owes ? 'text-red-700' : 'text-muted'}`}>{owes ? eur(s.debt_cents) : 'Al día'}</span></button>) })}</div>}</Card>
            <div className="grid min-w-0 items-start gap-4 xl:grid-cols-2"><Progress sid={sel} title="Progreso" /><Pagos sid={sel} /></div>
          </div></>}
        </div>
      </main>
    </div>)
}
