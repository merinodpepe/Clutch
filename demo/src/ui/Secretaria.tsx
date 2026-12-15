import { useState } from 'react'
import { Progress, Pagos } from './Alumno'
import { SlotPicker } from './Slots'
import { DayRoad } from './Road'
import { Badge, Btn, Card, Empty, Icon, Loading, Row, Time, dayKey, dayLbl, dayLong, eur, hour, iso, relDay, useAct, useC, useData, CONCEPT, type IconName } from './kit'
import { ACTORS } from '../data/actors'

type Tab = 'panel' | 'agenda' | 'espera' | 'pagos' | 'alumnos'
const NAV: [Tab, string, IconName][] = [['panel', 'Hoy', 'sun'], ['agenda', 'Agenda', 'calendar'], ['espera', 'Lista de espera', 'queue'], ['pagos', 'Pagos', 'wallet'], ['alumnos', 'Alumnos', 'users']]

export function SecretariaApp() {
  const { api, actor, send } = useC(); const act = useAct()
  const [tab, setTab] = useState<Tab>('panel'); const [sel, setSel] = useState<string>(ACTORS.ana.studentId)
  const [confirm, setConfirm] = useState<string | null>(null)
  const from = new Date(); from.setHours(0, 0, 0, 0)
  const lessons = useData(() => api.allLessons(actor, from.toISOString(), new Date(+from + 14 * 864e5).toISOString()))
  const students = useData(() => api.students(actor)); const charges = useData(() => api.openCharges(actor)); const wait = useData(() => api.waitlist(actor))
  const today = dayKey(new Date()); const debt = students?.reduce((a, s) => a + Number(s.debt_cents), 0) ?? 0
  const todayL = lessons?.filter((l) => dayKey(l.starts_at) === today)

  const Lesson = ({ l, cancel }: { l: any; cancel?: boolean }) => (
    <div className="border-b border-line py-3 last:border-0">
      <div className="flex items-center gap-4">
        <Time at={l.starts_at} className={`w-14 text-xl ${l.status.startsWith('cancelled') ? 'text-stone-400 line-through decoration-1' : ''}`} />
        <div className="min-w-0 flex-1"><div className="truncate text-sm font-semibold">{l.student}</div><div className="truncate text-xs text-muted">con {l.instructor} · {l.vehicle}</div></div>
        <Badge s={l.status} />
        {cancel && l.status === 'scheduled' && confirm !== l.id && <Btn kind="danger" size="sm" onClick={() => setConfirm(l.id)}>Cancelar</Btn>}
      </div>
      {confirm === l.id && <div className="reveal mt-3 flex items-center gap-3 rounded-xl bg-red-50 p-3 text-sm text-red-900">
        <p className="flex-1">¿Cancelar la práctica de <b>{l.student}</b>? El hueco quedará libre para ofrecerlo a la lista de espera.</p>
        <Btn kind="danger" size="sm" onClick={() => act(() => api.cancel(actor, l.id, 'Cancelada por la escuela'), 'Práctica cancelada: el hueco puede ofrecerse').then(() => setConfirm(null))}>Sí, cancelar</Btn>
        <Btn kind="ghost" size="sm" onClick={() => setConfirm(null)}>Mantener</Btn></div>}
    </div>)
  /** Lista agrupada por día, con cabecera «Hoy / Mañana / fecha». */
  const Lessons = ({ list, cancel, empty }: { list?: any[]; cancel?: boolean; empty: string }) => {
    if (!list) return <Loading />
    if (!list.length) return <Empty icon="calendar" t={empty} />
    const g = new Map<string, any[]>(); list.forEach((l) => { const k = dayKey(l.starts_at); g.set(k, [...(g.get(k) ?? []), l]) })
    return <>{[...g.values()].map((ls) => <div key={dayKey(ls[0].starts_at)} className="mb-2 last:mb-0">
      {(g.size > 1 || dayKey(ls[0].starts_at) !== today) && <h3 className="sticky top-0 z-10 -mx-1 bg-white/95 px-1 pt-2 pb-1 text-[13px] font-semibold text-muted backdrop-blur first-letter:uppercase">{relDay(ls[0].starts_at)}{relDay(ls[0].starts_at) !== dayLbl(ls[0].starts_at) && <span className="font-normal"> · {dayLbl(ls[0].starts_at)}</span>}</h3>}
      {ls.map((l) => <Lesson key={l.id} l={l} cancel={cancel} />)}</div>)}</>
  }
  // Ofrece el primer hueco libre (práctica cancelada reciente) a la primera persona en espera y "envía" el enlace.
  const offer = async (entry: any, l: any) => {
    const t = await api.offerSlot(actor, actor.uid, entry.id, l.instructor_id, l.vehicle_id, iso(l.starts_at), iso(l.ends_at))
    send({ to: entry.student_id, token: t, text: `Hola ${entry.student.split(' ')[0]}, se ha liberado una práctica el ${dayLbl(l.starts_at)} a las ${hour(l.starts_at)}. Tienes 2 horas para aceptarla (enlace de un solo uso).` })
  }
  const freed = lessons?.filter((l) => l.status === 'cancelled_by_school' && new Date(l.starts_at) > new Date()) ?? []
  const waiting = wait?.filter((w) => w.status === 'waiting') ?? []
  const overdue = charges?.filter((c) => c.status === 'overdue') ?? []

  /** Una tarea pendiente: dice qué, cuánto, y lleva a donde se resuelve. */
  const Todo = ({ icon, title, detail, to, tone = '' }: { icon: IconName; title: string; detail: string; to: Tab; tone?: string }) => (
    <button onClick={() => setTab(to)} className="group flex w-full items-center gap-3.5 rounded-xl px-3 py-3 text-left transition-colors duration-150 hover:bg-stone-50">
      <span className={`grid size-10 shrink-0 place-items-center rounded-xl ${tone || 'bg-stone-100 text-stone-600'}`}><Icon n={icon} /></span>
      <span className="min-w-0 flex-1"><span className="block text-sm font-semibold">{title}</span><span className="block text-xs text-muted">{detail}</span></span>
      <Icon n="arrow" className="size-4 text-stone-400 transition-transform duration-150 group-hover:translate-x-0.5 group-hover:text-ink" />
    </button>)
  const todos = [
    charges?.length ? <Todo key="c" icon="wallet" to="pagos" tone={overdue.length ? 'bg-red-50 text-red-700' : ''} title={`${charges.length} ${charges.length === 1 ? 'cobro pendiente' : 'cobros pendientes'}`} detail={`${eur(debt)} por cobrar${overdue.length ? ` · ${overdue.length} vencido${overdue.length > 1 ? 's' : ''}` : ''}`} /> : null,
    freed.length ? <Todo key="f" icon="calendar" to="espera" tone="bg-brand-wash text-brand-dark" title={`${freed.length} ${freed.length === 1 ? 'hueco liberado' : 'huecos liberados'}`} detail="Ofrécelo a quien espera" /> : null,
    waiting.length ? <Todo key="w" icon="queue" to="espera" title={`${waiting.length} en lista de espera`} detail="Esperando a que se libere un hueco" /> : null,
  ].filter(Boolean)

  return (
    <div className="flex h-full">
      <aside className="flex w-60 shrink-0 flex-col bg-ink p-3 text-stone-300">
        <div className="pt-3" />
        <nav aria-label="Secciones" className="space-y-0.5">
          {NAV.map(([k, l, i]) => { const on = tab === k; const n = k === 'espera' ? wait?.length : k === 'pagos' ? charges?.length : 0; return (
            <button key={k} onClick={() => setTab(k)} aria-current={on ? 'page' : undefined}
              className={`flex min-h-11 w-full items-center gap-3 rounded-xl px-3 text-left text-sm font-medium transition-colors duration-150 ${on ? 'bg-white/10 text-white' : 'hover:bg-white/5 hover:text-white'}`}>
              <Icon n={i} className={`size-5 ${on ? 'text-brand' : 'text-stone-500'}`} /><span className="flex-1">{l}</span>
              {n ? <span className="tnum rounded-full bg-white/10 px-2 py-0.5 text-xs font-semibold text-white">{n}</span> : null}
            </button>) })}
        </nav>
        <div className="mt-auto flex items-center gap-3 rounded-xl px-3 py-3">
          <span className="grid size-9 place-items-center rounded-full bg-brand-dark text-sm font-bold text-white" aria-hidden="true">{actor.name[0]}</span>
          <div className="min-w-0 text-[13px] leading-tight"><div className="truncate font-semibold text-white">{actor.name}</div><div className="truncate text-stone-400">Autoescuela Demo</div></div>
        </div>
      </aside>
      <main className="flex-1 overflow-y-auto">
        <div className="mx-auto max-w-6xl space-y-5 p-8">
        {tab === 'panel' && <>
          <header className="flex items-end justify-between gap-6">
            <div><p className="text-sm text-muted">Hola, {actor.name.split(' ')[0]}. Esto es lo que pasa hoy en la autoescuela.</p><h1 className="mt-1 font-road text-[44px] leading-none font-extrabold tracking-[-0.03em] first-letter:uppercase">{dayLong(new Date())}</h1></div>
          </header>
          <DayRoad lessons={lessons} />
          <div className="grid grid-cols-[1fr_360px] items-start gap-5">
            <Card title="Próximas prácticas" action={<Btn kind="quiet" size="sm" onClick={() => setTab('agenda')}>Ver agenda</Btn>}><Lessons list={lessons?.filter((l) => dayKey(l.starts_at) >= today).slice(0, 6)} empty="Nada programado en los próximos días. Reserva una práctica desde Agenda." /></Card>
            <Card title="Pendiente" hint="Lo que espera una acción tuya.">
              {!students || !charges || !wait ? <Loading /> : todos.length ? <div className="-mx-3 -my-1">{todos}</div> : <Empty icon="check" t="Todo al día. No hay cobros ni huecos por gestionar." />}
            </Card>
          </div></>}
        {tab === 'agenda' && <>
          <h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Agenda</h1>
          <div className="grid grid-cols-[1fr_400px] items-start gap-5">
            <Card title="Próximas 2 semanas"><Lessons list={lessons} cancel empty="No hay prácticas en las próximas dos semanas." /></Card>
            <div className="space-y-3">
              <label className="block text-[13px] font-semibold text-muted">Reservar para
                <select value={sel} onChange={(e) => setSel(e.target.value)} className="mt-1.5 block min-h-11 w-full rounded-xl border border-line bg-white px-3 text-sm font-medium text-ink">{students?.map((s) => <option key={s.id} value={s.id}>{s.first_name} {s.last_name}</option>)}</select></label>
              <SlotPicker studentId={sel} title="Elegir hueco" />
            </div>
          </div></>}
        {tab === 'espera' && <>
          <h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Lista de espera</h1>
          <div className="grid grid-cols-2 items-start gap-5">
            <Card title="Huecos liberados" hint="Prácticas canceladas por la escuela que aún no han pasado.">
              {!lessons ? <Loading /> : !freed.length ? <Empty icon="calendar" t="No hay huecos libres. Al cancelar una práctica en Agenda, aparecerá aquí para ofrecerla."><Btn kind="ghost" size="sm" onClick={() => setTab('agenda')}>Ir a Agenda</Btn></Empty> : freed.map((l) => (
                <Row key={l.id}><Time at={l.starts_at} className="w-14 text-xl" /><div className="min-w-0 flex-1"><div className="text-sm font-semibold first-letter:uppercase">{relDay(l.starts_at)}</div><div className="text-xs text-muted">con {l.instructor}</div></div>
                  <Btn disabled={!waiting.length} onClick={() => act(() => offer(waiting[0], l), 'Oferta enviada con enlace de un solo uso')}>Ofrecer al primero en espera</Btn></Row>))}
            </Card>
            <Card title="En espera" hint="Por orden de llegada.">
              {!wait ? <Loading /> : !wait.length ? <Empty icon="queue" t="Nadie en espera." /> : wait.map((w, i) => (
                <Row key={w.id}><span className="tnum grid size-8 shrink-0 place-items-center rounded-full bg-stone-100 font-road text-sm font-bold">{i + 1}</span>
                  <div className="min-w-0 flex-1"><div className="text-sm font-semibold">{w.student}</div><div className="text-xs text-muted">Prefiere martes y jueves de 16:00 a 20:00</div></div><Badge s={w.status} /></Row>))}
            </Card>
          </div></>}
        {tab === 'pagos' && <>
          <div className="flex items-end justify-between"><h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Pagos</h1>
            {charges?.length ? <p className="text-sm text-muted">Por cobrar <span className="tnum ml-1 font-road text-xl font-extrabold text-ink">{eur(debt)}</span></p> : null}</div>
          <Card title="Cobros pendientes">{!charges ? <Loading /> : !charges.length ? <Empty icon="check" t="Todo cobrado. No queda nada pendiente." /> : charges.map((c) => (
            <Row key={c.charge_id}>
              <div className="min-w-0 flex-1"><div className="text-sm"><b className="font-semibold">{c.student}</b> · {CONCEPT[c.concept] ?? c.concept}</div><div className="tnum text-xs text-muted">Pagado {eur(c.paid_cents)} de {eur(c.amount_cents)}</div></div>
              <Badge s={c.status} /><span className="tnum w-24 text-right font-road text-lg font-bold">{eur(c.pending_cents)}</span>
              <Btn kind="ghost" size="sm" icon="wallet" onClick={() => act(() => api.registerPayment(actor, actor.uid, c.student_id, c.charge_id, Math.min(5000, Number(c.pending_cents)), 'cash'), 'Cobro de hasta 50 € registrado')}>Cobrar 50 € efectivo</Btn></Row>))}</Card></>}
        {tab === 'alumnos' && <>
          <h1 className="font-road text-[28px] font-extrabold tracking-[-0.02em]">Alumnos</h1>
          <div className="grid grid-cols-[340px_1fr] items-start gap-5">
            <Card title={`${students?.length ?? ''} alumnos`}>{!students ? <Loading /> : <div className="-mx-2 space-y-0.5">{students.map((s) => { const on = sel === s.id; const owes = Number(s.debt_cents) > 0; return (
              <button key={s.id} onClick={() => setSel(s.id)} aria-pressed={on} className={`flex min-h-14 w-full items-center gap-3 rounded-xl px-2 text-left transition-colors duration-150 ${on ? 'bg-brand-wash' : 'hover:bg-stone-50'}`}>
                <span className={`grid size-9 shrink-0 place-items-center rounded-full text-sm font-bold ${on ? 'bg-brand-dark text-white' : 'bg-stone-100 text-stone-600'}`} aria-hidden="true">{s.first_name[0]}</span>
                <span className="min-w-0 flex-1"><span className="block truncate text-sm font-semibold">{s.first_name} {s.last_name}</span><span className="block text-xs text-muted">{s.lessons_remaining != null ? `${s.lessons_remaining} clases restantes` : 'Sin bono'}</span></span>
                <span className={`tnum text-sm font-semibold ${owes ? 'text-red-700' : 'text-muted'}`}>{owes ? eur(s.debt_cents) : 'Al día'}</span></button>) })}</div>}</Card>
            <div className="grid grid-cols-2 items-start gap-5"><Progress sid={sel} title="Progreso" /><Pagos sid={sel} /></div>
          </div></>}
        </div>
      </main>
    </div>)
}
