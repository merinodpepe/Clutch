import { useState } from 'react'
import { Progress, Pagos } from './Alumno'
import { SlotPicker } from './Slots'
import { Badge, Btn, Card, Empty, Stat, dayKey, dayLbl, eur, hour, iso, useAct, useC, useData, CONCEPT } from './kit'
import { ACTORS } from '../data/actors'

const NAV = [['panel', 'Panel del día'], ['agenda', 'Agenda'], ['espera', 'Lista de espera'], ['pagos', 'Pagos'], ['alumnos', 'Alumnos']]

export function SecretariaApp() {
  const { api, actor, send } = useC(); const act = useAct()
  const [tab, setTab] = useState('panel'); const [sel, setSel] = useState<string>(ACTORS.ana.studentId)
  const from = new Date(); from.setHours(0, 0, 0, 0)
  const lessons = useData(() => api.allLessons(actor, from.toISOString(), new Date(+from + 14 * 864e5).toISOString()))
  const students = useData(() => api.students(actor)); const charges = useData(() => api.openCharges(actor)); const wait = useData(() => api.waitlist(actor))
  const today = dayKey(new Date()); const debt = students?.reduce((a, s) => a + Number(s.debt_cents), 0) ?? 0
  const Lessons = ({ list, cancel }: { list: any[]; cancel?: boolean }) => <>{!list.length && <Empty t="Nada programado." />}{list.map((l) => (
    <div key={l.id} className="flex items-center justify-between border-b border-stone-100 py-2 text-sm last:border-0">
      <div className="w-40 capitalize"><b>{hour(l.starts_at)}</b> <span className="text-stone-400">{dayLbl(l.starts_at)}</span></div>
      <div className="flex-1">{l.student} <span className="text-stone-400">con {l.instructor} · {l.vehicle}</span></div><Badge s={l.status} />
      {cancel && l.status === 'scheduled' && <Btn kind="danger" className="ml-3" onClick={() => act(() => api.cancel(actor, l.id, 'Cancelada por la escuela'), 'Práctica cancelada: el hueco puede ofrecerse')}>Cancelar</Btn>}
    </div>))}</>
  // Ofrece el primer hueco libre (práctica cancelada reciente) a la primera persona en espera y "envía" el enlace.
  const offer = async (entry: any, l: any) => {
    const t = await api.offerSlot(actor, actor.uid, entry.id, l.instructor_id, l.vehicle_id, iso(l.starts_at), iso(l.ends_at))
    send({ to: entry.student_id, token: t, text: `Hola ${entry.student.split(' ')[0]}, se ha liberado una práctica el ${dayLbl(l.starts_at)} a las ${hour(l.starts_at)}. Tienes 2 horas para aceptarla (enlace de un solo uso).` })
  }
  const freed = lessons?.filter((l) => l.status === 'cancelled_by_school' && new Date(l.starts_at) > new Date()) ?? []
  return (
    <div className="flex h-full">
      <aside className="w-56 shrink-0 bg-stone-900 p-4 text-stone-300"><div className="mb-6 text-xl font-bold text-white">Clutch<span className="text-brand">.</span></div>
        {NAV.map(([k, l]) => <button key={k} onClick={() => setTab(k)} className={`mb-1 block w-full rounded-lg px-3 py-2 text-left text-sm ${tab === k ? 'bg-brand text-white' : 'hover:bg-stone-800'}`}>{l}{k === 'espera' && wait?.length ? ` (${wait.length})` : ''}</button>)}
        <div className="mt-8 text-xs text-stone-500">Autoescuela Demo<br />{actor.name}</div></aside>
      <main className="flex-1 space-y-4 overflow-y-auto p-6">
        {tab === 'panel' && <>
          <div className="grid grid-cols-4 gap-4"><Card><Stat label="Prácticas hoy" value={lessons?.filter((l) => dayKey(l.starts_at) === today && l.status !== 'cancelled_by_school').length ?? '–'} /></Card>
            <Card><Stat label="Deuda total" value={eur(debt)} tone="text-red-600" /></Card><Card><Stat label="Cobros pendientes" value={charges?.length ?? '–'} /></Card><Card><Stat label="En lista de espera" value={wait?.length ?? '–'} /></Card></div>
          <Card title="Agenda de hoy"><Lessons list={lessons?.filter((l) => dayKey(l.starts_at) === today) ?? []} /></Card>
          <Card title="Próximos días"><Lessons list={lessons?.filter((l) => dayKey(l.starts_at) > today).slice(0, 6) ?? []} /></Card></>}
        {tab === 'agenda' && <div className="grid grid-cols-2 gap-4"><Card title="Próximas 2 semanas"><Lessons list={lessons ?? []} cancel /></Card>
          <div className="space-y-3"><select value={sel} onChange={(e) => setSel(e.target.value)} className="rounded-lg border border-stone-300 bg-white p-2 text-sm">{students?.map((s) => <option key={s.id} value={s.id}>{s.first_name} {s.last_name}</option>)}</select><SlotPicker studentId={sel} title="Reservar para el alumno" /></div></div>}
        {tab === 'espera' && <>
          <Card title="Lista de espera">{!wait?.length && <Empty t="Nadie en espera." />}{wait?.map((w) => (
            <div key={w.id} className="flex items-center justify-between border-b border-stone-100 py-2 text-sm last:border-0"><div><b>{w.student}</b><div className="text-xs text-stone-500">Prefiere martes y jueves de 16:00 a 20:00</div></div><Badge s={w.status} /></div>))}</Card>
          <Card title="Huecos liberados">{!freed.length && <Empty t="Cancela una práctica en Agenda para liberar un hueco." />}{freed.map((l) => (
            <div key={l.id} className="flex items-center justify-between py-2 text-sm"><span>{dayLbl(l.starts_at)} {hour(l.starts_at)} · {l.instructor}</span>
              <Btn disabled={!wait?.some((w) => w.status === 'waiting')} onClick={() => act(() => offer(wait!.find((w) => w.status === 'waiting'), l), 'Oferta enviada con enlace de un solo uso')}>Ofrecer al primero en espera</Btn></div>))}</Card></>}
        {tab === 'pagos' && <Card title="Cobros pendientes">{!charges?.length && <Empty t="Todo cobrado." />}{charges?.map((c) => (
          <div key={c.charge_id} className="flex items-center justify-between border-b border-stone-100 py-2 text-sm last:border-0"><div className="flex-1"><b>{c.student}</b> · {CONCEPT[c.concept] ?? c.concept}<div className="text-xs text-stone-400">Pagado {eur(c.paid_cents)} de {eur(c.amount_cents)}</div></div>
            <Badge s={c.status} /><span className="mx-4 w-20 text-right font-semibold">{eur(c.pending_cents)}</span>
            <Btn onClick={() => act(() => api.registerPayment(actor, actor.uid, c.student_id, c.charge_id, Math.min(5000, Number(c.pending_cents)), 'cash'), 'Cobro de hasta 50 € registrado')}>Cobrar 50 € efectivo</Btn></div>))}</Card>}
        {tab === 'alumnos' && <div className="grid grid-cols-2 gap-4"><Card title="Alumnos">{students?.map((s) => (
          <button key={s.id} onClick={() => setSel(s.id)} className={`flex w-full items-center justify-between rounded-lg px-2 py-2 text-left text-sm ${sel === s.id ? 'bg-orange-50' : ''}`}><span>{s.first_name} {s.last_name}<div className="text-xs text-stone-400">{s.lessons_remaining != null ? `${s.lessons_remaining} clases restantes` : 'Sin bono'}</div></span>
            <span className={Number(s.debt_cents) > 0 ? 'text-red-600' : 'text-emerald-600'}>{eur(s.debt_cents)}</span></button>))}</Card>
          <div className="space-y-3"><Progress sid={sel} /><Pagos sid={sel} /></div></div>}
      </main>
    </div>)
}
