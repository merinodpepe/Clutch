import { useState } from 'react'
import { SlotPicker } from './Slots'
import { Badge, Btn, Card, Empty, Stat, dayLbl, eur, hour, iso, useAct, useC, useData, CONCEPT } from './kit'

const SKILL: Record<string, string> = { vehicle_control: 'Control del vehículo', starting_stopping: 'Arranque y parada', gear_changes: 'Cambio de marchas', steering: 'Dirección', mirrors_signals: 'Retrovisores y señales', roundabouts: 'Rotondas', intersections_priority: 'Intersecciones', lane_changes_overtaking: 'Cambios de carril', merging: 'Incorporaciones', urban_driving: 'Conducción urbana', highway_driving: 'Autovía', parking_parallel: 'Aparcar en línea', parking_battery: 'Aparcar en batería', reversing: 'Marcha atrás', hill_start: 'Arranque en cuesta', pedestrians_crossings: 'Pasos de peatones', speed_adaptation: 'Adaptación de velocidad', traffic_signs: 'Señales', safe_distance: 'Distancia de seguridad', anticipation: 'Anticipación' }

/** Progreso: todo sale de v_pack_usage / v_student_progress / v_student_skill_progress. */
export function Progress({ sid }: { sid: string }) {
  const { api, actor } = useC()
  const pack = useData(() => api.myPack(actor, sid), [sid]); const prog = useData(() => api.myProgress(actor, sid), [sid]); const skills = useData(() => api.mySkills(actor, sid), [sid])
  return (
    <Card title="Mi progreso">
      <div className="mb-3 grid grid-cols-3 gap-2">
        <Stat label="Clases restantes" value={pack ? pack.lessons_remaining : '–'} tone="text-brand" />
        <Stat label="Reservadas" value={pack?.lessons_reserved ?? 0} />
        <Stat label="Nota media" value={prog?.avg_overall_score ? Number(prog.avg_overall_score).toFixed(1) : '–'} />
      </div>
      {pack && <div className="mb-3"><div className="h-2 rounded-full bg-stone-100"><div className="h-2 rounded-full bg-brand" style={{ width: `${(100 * pack.lessons_used) / pack.lessons_total}%` }} /></div>
        <div className="mt-1 text-xs text-stone-500">{pack.name}: {pack.lessons_used} de {pack.lessons_total} usadas</div></div>}
      {prog?.ready_for_exam_proposed && <p className="mb-2 rounded-md bg-emerald-50 p-2 text-xs text-emerald-800">Tu profesor propone que ya estás listo para el examen.</p>}
      {skills?.map((s) => <div key={s.skill} className="mb-1.5"><div className="flex justify-between text-xs"><span>{SKILL[s.skill] ?? s.skill}</span><span className="text-stone-400">{Number(s.avg_score).toFixed(1)}/5</span></div>
        <div className="h-1.5 rounded-full bg-stone-100"><div className="h-1.5 rounded-full bg-stone-800" style={{ width: `${(Number(s.avg_score) / 5) * 100}%` }} /></div></div>)}
    </Card>
  )
}

export function Pagos({ sid }: { sid: string }) {
  const { api, actor } = useC()
  const bal = useData(() => api.myBalance(actor, sid), [sid]); const ch = useData(() => api.myCharges(actor, sid), [sid]); const pay = useData(() => api.myPayments(actor, sid), [sid])
  return (
    <Card title="Pagos">
      <div className="mb-3 flex justify-between"><Stat label="Pendiente de pago" value={eur(bal?.debt_cents ?? 0)} tone={Number(bal?.debt_cents) > 0 ? 'text-red-600' : 'text-emerald-600'} /><Stat label="Pagado" value={eur(bal?.paid_cents ?? 0)} /></div>
      {ch?.map((c) => <div key={c.charge_id} className="flex items-center justify-between border-t border-stone-100 py-2 text-sm"><div><div>{CONCEPT[c.concept] ?? c.concept}</div><div className="text-xs text-stone-400">{eur(c.paid_cents)} de {eur(c.amount_cents)}</div></div><Badge s={c.status} /></div>)}
      {pay?.length ? <div className="mt-2 border-t border-stone-100 pt-2 text-xs text-stone-500">Último pago: {eur(pay[0].amount_cents)} · {dayLbl(pay[0].paid_at)}</div> : null}
    </Card>
  )
}

export function Clases({ sid }: { sid: string }) {
  const { api, actor } = useC()
  const act = useAct()
  const les = useData(() => api.myLessons(actor, sid), [sid])
  const [confirm, setConfirm] = useState<string | null>(null)
  const cfg = useData(() => api.school(actor))
  const up = les?.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) > new Date()) ?? []
  const past = les?.filter((l) => !up.includes(l)).slice(0, 4) ?? []
  const late = (l: any) => cfg && (new Date(l.starts_at).getTime() - Date.now()) / 36e5 < Number(cfg.cancellation_notice_hours)
  return (
    <Card title="Mis clases">
      {up.length === 0 && <Empty t="No tienes prácticas reservadas." />}
      {up.map((l) => <div key={l.id} className="border-b border-stone-100 py-2 text-sm last:border-0">
        <div className="flex items-center justify-between"><div><div className="font-medium capitalize">{dayLbl(l.starts_at)} · {hour(l.starts_at)}</div><div className="text-xs text-stone-500">con {l.instructor}</div></div>
          {confirm === l.id ? null : <Btn kind="danger" onClick={() => setConfirm(l.id)}>Cancelar</Btn>}</div>
        {confirm === l.id && <div className="mt-2 rounded-md bg-amber-50 p-2 text-xs">
          {late(l) ? `Quedan menos de ${cfg?.cancellation_notice_hours} h: ${cfg?.late_cancellation_consumes_credit ? 'esta cancelación consumirá una clase del bono.' : 'cancelación tardía.'}` : 'Cancelación a tiempo: no se consume clase.'}
          <div className="mt-2 flex gap-2"><Btn kind="danger" onClick={() => act(async () => { const c = await api.cancel(actor, l.id); setConfirm(null); return c }, 'Práctica cancelada')}>Confirmar</Btn><Btn kind="ghost" onClick={() => setConfirm(null)}>Volver</Btn></div></div>}
      </div>)}
      {past.length > 0 && <div className="mt-3 text-xs font-semibold uppercase text-stone-400">Anteriores</div>}
      {past.map((l) => <div key={l.id} className="flex items-center justify-between py-1.5 text-sm"><span className="capitalize">{dayLbl(l.starts_at)} · {l.instructor}</span><Badge s={l.status} /></div>)}
    </Card>
  )
}

export function Espera({ sid }: { sid: string }) {
  const { api, actor, inbox, bump, toast } = useC()
  const act = useAct()
  const entry = useData(() => api.myWaitEntry(actor, sid), [sid]); const offers = useData(() => api.myOffers(actor), [sid])
  const mine = inbox.filter((m) => m.to === sid && m.token)
  const e = entry?.[0]
  return (
    <Card title="Lista de espera">
      {!e || ['booked', 'cancelled', 'expired'].includes(e.status)
        ? <><Empty t="¿Sin hueco que te encaje? Apúntate y te avisamos si se libera uno." /><Btn onClick={() => act(() => api.joinWaitlist(actor, sid, [2, 4], '16:00', '20:00'), 'Apuntado a la lista de espera')}>Apuntarme (mar/jue tarde)</Btn></>
        : <div className="mb-2 text-sm">Estás en lista de espera <Badge s={e.status} /><div className="mt-1 text-xs text-stone-500">Preferencia: martes y jueves, 16:00–20:00</div></div>}
      {(offers?.[0]?.recipient_status === 'accepted' ? [] : mine).map((m) => <div key={m.id} className="mt-2 rounded-lg border border-orange-200 bg-orange-50 p-3 text-sm">
        <div className="mb-1 text-xs font-semibold text-orange-700">Mensaje de la autoescuela (WhatsApp simulado)</div>{m.text}
        <div className="mt-2"><Btn onClick={async () => { try { const r = await api.accept(actor, m.token!); toast(r.result === 'booked' ? '¡Hueco reservado!' : ({ too_late: 'Llegas tarde: el hueco ya se ha ocupado.', expired: 'La oferta ha caducado.', unavailable: 'El hueco ya no está disponible.', invalid: 'Enlace no válido o ya usado.' } as Record<string, string>)[r.result] ?? r.result, r.result !== 'booked'); bump() } catch (er: any) { toast(er.message, true) } }}>Aceptar el hueco</Btn></div></div>)}
      {offers?.length ? <div className="mt-2 text-xs text-stone-400">Ofertas recibidas: {offers.length} · estado {offers[0].recipient_status}</div> : null}
    </Card>
  )
}

export function AlumnoApp() {
  const { api, actor } = useC(); const sid = (actor as any).studentId as string
  const [tab, setTab] = useState('inicio')
  const tabs: [string, string][] = [['inicio', 'Inicio'], ['reservar', 'Reservar'], ['clases', 'Clases'], ['pagos', 'Pagos']]
  const me = useData(() => api.me(actor))
  return (<>
    <header className="bg-stone-900 px-5 pb-4 pt-6 text-white"><div className="text-xs text-stone-400">Clutch · Autoescuela Demo</div><div className="text-lg font-semibold">Hola, {me?.first_name ?? actor.name.split(' ')[0]}</div></header>
    <div className="flex-1 space-y-3 overflow-y-auto p-3">
      {tab === 'inicio' && <><Progress sid={sid} /><Espera sid={sid} /></>}
      {tab === 'reservar' && <><SlotPicker studentId={sid} /><Espera sid={sid} /></>}
      {tab === 'clases' && <Clases sid={sid} />}
      {tab === 'pagos' && <Pagos sid={sid} />}
    </div>
    <nav className="grid grid-cols-4 border-t border-stone-200 bg-white text-xs">{tabs.map(([k, l]) => <button key={k} onClick={() => setTab(k)} className={`py-3 ${tab === k ? 'font-semibold text-brand' : 'text-stone-500'}`}>{l}</button>)}</nav>
  </>)
}
