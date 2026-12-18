import { useState } from 'react'
import { SlotPicker } from './Slots'
import { AppHeader, PlateL, Sign, Badge, Btn, Card, Empty, Icon, Loading, Row, STATUS, Stat, TabBar, Time, dayLbl, dayLong, eur, hour, iso, relDay, useAct, useC, useData, CONCEPT, type Msg } from './kit'

const SKILL: Record<string, string> = { vehicle_control: 'Control del vehículo', starting_stopping: 'Arranque y parada', gear_changes: 'Cambio de marchas', steering: 'Dirección', mirrors_signals: 'Retrovisores y señales', roundabouts: 'Rotondas', intersections_priority: 'Intersecciones', lane_changes_overtaking: 'Cambios de carril', merging: 'Incorporaciones', urban_driving: 'Conducción urbana', highway_driving: 'Autovía', parking_parallel: 'Aparcar en línea', parking_battery: 'Aparcar en batería', reversing: 'Marcha atrás', hill_start: 'Arranque en cuesta', pedestrians_crossings: 'Pasos de peatones', speed_adaptation: 'Adaptación de velocidad', traffic_signs: 'Señales', safe_distance: 'Distancia de seguridad', anticipation: 'Anticipación' }

/** El bono como línea discontinua de carretera: un tramo por clase; los usados, en tinta. */
const Road = ({ used, total }: { used: number; total: number }) => (
  <div className="flex gap-1" role="img" aria-label={`${used} de ${total} clases usadas`}>
    {Array.from({ length: total }, (_, i) => <span key={i} className={`h-2 flex-1 rounded-[2px] ${i < used ? 'bg-ink' : 'bg-stone-200'}`} />)}
  </div>
)

/** Progreso: todo sale de v_pack_usage / v_student_progress / v_student_skill_progress. */
export function Progress({ sid, title = 'Mi progreso', bono = true }: { sid: string; title?: string; bono?: boolean }) {
  const { api, actor } = useC()
  const pack = useData(() => api.myPack(actor, sid), [sid]); const prog = useData(() => api.myProgress(actor, sid), [sid]); const skills = useData(() => api.mySkills(actor, sid), [sid])
  const completed = useData(() => api.completedLessons(actor, sid), [sid])
  const feedback = useData(() => !bono && actor.role === 'alumno' ? api.myEvaluations(actor) : Promise.resolve([]))
  return (
    <Card title={title}>
      {!bono ? null : pack ? <div className="mb-5">
        <div className="mb-3 flex items-baseline gap-3">
          <span className="tnum font-road text-[44px] leading-none font-extrabold tracking-[-0.03em] text-brand-dark">{pack.lessons_remaining}</span><span className="text-sm font-medium">{pack.lessons_remaining === 1 ? 'clase te queda' : 'clases te quedan'} en el bono</span>
        </div>
        <Road used={pack.lessons_used} total={pack.lessons_total} />
        <div className="mt-2 flex justify-between gap-3 text-xs text-muted"><span className="truncate">{pack.name}</span><span className="tnum shrink-0">{pack.lessons_used} de {pack.lessons_total} créditos usados</span></div>
      </div> : pack === null ? <p className="mb-5 text-sm text-muted">Sin bono de prácticas activo.</p> : null}
      <div className={`grid grid-cols-2 gap-3 ${bono ? 'border-t border-line pt-4' : ''}`}>
        <Stat label="Prácticas completadas" value={completed ?? '–'} />
        <Stat label="Nota media" value={prog?.avg_overall_score ? <>{Number(prog.avg_overall_score).toFixed(1).replace('.', ',')}<span className="text-base text-muted"> /5</span></> : '–'} />
      </div>
      {prog && <p className="mt-2 text-xs text-muted">{prog.evaluations_count} {Number(prog.evaluations_count) === 1 ? 'evaluación' : 'evaluaciones'}</p>}
      {feedback?.[0]?.comment_for_student && <blockquote className="mt-3 border-l-2 border-sign pl-3 text-sm text-muted">{feedback[0].comment_for_student}</blockquote>}
      {prog?.ready_for_exam_proposed && <p className="mt-4 flex items-center gap-2.5 rounded-xl bg-emerald-50 p-3 text-sm font-medium text-emerald-800"><Icon n="check" className="size-5 shrink-0" />Tu profesor propone que ya estás listo para el examen.</p>}
      {skills?.length ? <div className="mt-5 space-y-3 border-t border-line pt-4">
        <h3 className="text-[13px] font-semibold text-muted">Por maniobra</h3>
        {skills.map((s) => { const v = Number(s.avg_score); return (
          <div key={s.skill}><div className="mb-1.5 flex justify-between text-sm"><span>{SKILL[s.skill] ?? s.skill}</span><span className="tnum font-semibold">{v.toFixed(1).replace('.', ',')}<span className="font-normal text-muted">/5</span></span></div>
            <div className="h-1.5 rounded-full bg-stone-100"><div className={`h-1.5 rounded-full ${v < 3 ? 'bg-amber-500' : 'bg-ink'}`} style={{ width: `${(v / 5) * 100}%` }} /></div></div>) })}
      </div> : null}
    </Card>
  )
}

export function Pagos({ sid, title = 'Pagos' }: { sid: string; title?: string }) {
  const { api, actor } = useC()
  const bal = useData(() => api.myBalance(actor, sid), [sid]); const ch = useData(() => api.myCharges(actor, sid), [sid]); const pay = useData(() => api.myPayments(actor, sid), [sid])
  const owes = Number(bal?.debt_cents) > 0
  return (
    <Card title={title}>
      <div className={`mb-4 rounded-xl p-4 ${owes ? 'bg-red-50' : 'bg-emerald-50'}`}>
        <div className={`text-[13px] font-medium ${owes ? 'text-red-800' : 'text-emerald-800'}`}>{owes ? 'Pendiente de pago' : 'Estás al día'}</div>
        <div className={`tnum mt-0.5 font-road text-[32px] leading-none font-extrabold tracking-[-0.02em] ${owes ? 'text-red-700' : 'text-emerald-800'}`}>{eur(bal?.debt_cents ?? 0)}</div>
        <div className={`mt-1.5 text-xs ${owes ? 'text-red-800' : 'text-emerald-800'}`}>Pagado hasta hoy: <span className="tnum font-semibold">{eur(bal?.paid_cents ?? 0)}</span></div>
      </div>
      {!ch ? <Loading rows={2} /> : !ch.length ? <Empty icon="wallet" t="No hay cobros todavía." /> : ch.map((c) => <Row key={c.charge_id}>
        <div className="min-w-0 flex-1"><div className="text-sm font-medium">{CONCEPT[c.concept] ?? c.concept}</div><div className="tnum text-xs text-muted">{eur(c.paid_cents)} de {eur(c.amount_cents)}</div></div><Badge s={c.status} /></Row>)}
      {pay?.length ? <div className="mt-3 text-xs text-muted">Último pago: <span className="tnum">{eur(pay[0].amount_cents)}</span> · {dayLbl(pay[0].paid_at)}</div> : null}
    </Card>
  )
}

/** Próxima práctica: lo primero que la alumna quiere saber al abrir la app. */
function Next({ sid, onBook }: { sid: string; onBook: () => void }) {
  const { api, actor } = useC()
  const les = useData(() => api.myLessons(actor, sid), [sid])
  if (!les) return <Loading rows={1} />
  const n = les.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) > new Date()).sort((a, b) => +new Date(a.starts_at) - +new Date(b.starts_at))[0]
  return n ? (
    <Sign label="Próxima práctica">
      <div className="flex items-center gap-4">
        <div className="min-w-0 flex-1 leading-tight">
          <h2 className="text-[13px] font-semibold text-white/90">Próxima práctica</h2>
          <div className="mt-1 font-road text-lg font-bold first-letter:uppercase">{relDay(n.starts_at)}</div>
          <div className="text-[13px] text-white/90">con {n.instructor}</div>
          {n.pickup_location && <div className="mt-1 text-[12px] text-white/90">{n.pickup_location}</div>}
        </div>
        <Time at={n.starts_at} className="shrink-0 text-[clamp(2rem,10vw,3rem)] leading-none" />
      </div>
    </Sign>
  ) : (
    <Sign label="Sin prácticas reservadas">
      <div className="flex items-center gap-4">
        <div className="flex-1 leading-tight"><div className="font-road text-lg leading-tight font-bold">Sin prácticas reservadas</div><div className="mt-0.5 text-[13px] text-white/85">Elige el día y la hora que te vengan bien.</div></div>
        <button onClick={onBook} className="inline-flex min-h-11 items-center gap-2 rounded-xl bg-white px-4 text-sm font-bold text-sign transition-transform duration-150 active:scale-[0.97]"><Icon n="calendar" className="size-[18px]" />Reservar</button>
      </div>
    </Sign>)
}

/** La escala del bono cuenta créditos consumidos, incluidos los que determine una ausencia. */
function BonoRoad({ sid }: { sid: string }) {
  const { api, actor } = useC()
  const pack = useData(() => api.myPack(actor, sid), [sid])
  if (!pack) return null
  return <section aria-label="Bono de prácticas" className="rounded-2xl border border-line bg-white px-4 py-3.5">
    <div className="mb-3 flex items-end justify-between gap-3">
      <div>
        <h2 className="text-[13px] font-semibold text-muted">Bono de prácticas</h2>
        <p className="mt-1 flex items-baseline gap-2"><strong className="tnum font-road text-5xl leading-none font-extrabold text-brand-dark">{pack.lessons_remaining}</strong>
          <span className="text-sm font-semibold">{Number(pack.lessons_remaining) === 1 ? 'crédito disponible' : 'créditos disponibles'}</span></p>
      </div>
      <span className="tnum text-right text-xs text-muted">{pack.lessons_used} de {pack.lessons_total}<br /> créditos usados</span>
    </div>
    <Road used={pack.lessons_used} total={pack.lessons_total} />
  </section>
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
  return (<>
    <Card title="Próximas">
      {!les ? <Loading rows={2} /> : up.length === 0 && <Empty icon="calendar" t="No tienes prácticas reservadas. Las verás aquí en cuanto reserves." />}
      {up.map((l) => <div key={l.id} className="border-b border-line py-3 last:border-0">
        <div className="flex items-center gap-4">
          <Time at={l.starts_at} className="w-16 text-2xl" />
          <div className="min-w-0 flex-1"><div className="text-sm font-semibold first-letter:uppercase">{relDay(l.starts_at)}</div><div className="text-xs text-muted">con {l.instructor}</div></div>
          {confirm !== l.id && <Btn kind="danger" size="sm" className="min-h-11" onClick={() => setConfirm(l.id)}>Cancelar</Btn>}
        </div>
        {confirm === l.id && <div className={`reveal mt-3 rounded-xl p-3.5 text-sm ${late(l) ? 'bg-amber-50 text-amber-900' : 'bg-stone-100'}`}>
          <p className="font-medium">{late(l) ? `Quedan menos de ${cfg?.cancellation_notice_hours} h para la práctica.` : 'Cancelas con tiempo.'}</p>
          <p className="mt-0.5 text-[13px]">{late(l) ? (cfg?.late_cancellation_consumes_credit ? 'Esta cancelación gastará una clase del bono.' : 'Contará como cancelación tardía.') : 'No se gasta ninguna clase del bono.'}</p>
          <div className="mt-3 flex gap-2"><Btn kind="danger" className="flex-1" onClick={() => act(async () => { const c = await api.cancel(actor, l.id); setConfirm(null); return c }, 'Práctica cancelada')}>Sí, cancelar</Btn><Btn kind="ghost" className="flex-1" onClick={() => setConfirm(null)}>Mantenerla</Btn></div></div>}
      </div>)}
    </Card>
    {past.length > 0 && <Card title="Anteriores">
      {past.map((l) => <Row key={l.id} className="min-h-12 py-2"><div className="min-w-0 flex-1"><div className="text-sm font-medium first-letter:uppercase">{dayLbl(l.starts_at)} <span className="tnum font-normal text-muted">· {hour(l.starts_at)}</span></div><div className="truncate text-xs text-muted">con {l.instructor}</div></div><Badge s={l.status} /></Row>)}
    </Card>}
  </>)
}

function pendingMessage(inbox: Msg[], sid: string, offers?: Record<string, any>[]) {
  return [...inbox].reverse().find((message) => message.to === sid && message.token &&
    offers?.some((offer) => offer.instructor_id === message.instructorId && iso(offer.starts_at) === message.startsAt &&
      offer.recipient_status === 'notified' && offer.offer_status === 'open' && new Date(offer.expires_at) > new Date()))
}

const ACCEPT_RESULTS: Record<string, string> = {
  too_late: 'Otra persona ya ha ocupado el hueco.', expired: 'La oferta ha caducado.',
  unavailable: 'El hueco ya no está disponible.', invalid: 'El aviso ya se utilizó o dejó de ser válido.',
}

export function Espera({ sid, offers, message, hasBooking }: { sid: string; offers?: Record<string, any>[]; message?: Msg; hasBooking?: boolean }) {
  const { api, actor, bump } = useC()
  const act = useAct()
  const entry = useData(() => api.myWaitEntry(actor, sid), [sid])
  const e = entry?.[0]
  const last = offers?.[0]
  const accepted = last?.recipient_status === 'accepted'
  const waiting = e?.status === 'waiting' || e?.status === 'offered'
  const accept = (token: string) => act(async () => {
    const result = await api.accept(actor, token)
    if (result.result !== 'booked') {
      bump()
      throw new Error(ACCEPT_RESULTS[result.result] ?? 'No se pudo reservar el hueco.')
    }
  }, 'Hueco reservado. Ya puedes ver tu próxima práctica.')

  return <Card title={message ? 'Te ofrecen una práctica' : 'Lista de espera'}
    className={message ? 'office-recovery' : ''}
    action={accepted ? <Badge s="accepted" /> : waiting && !message ? <Badge s={e.status} /> : undefined}>
    {message ? <div className="reveal">
      <p className="flex items-center gap-2 text-xs font-semibold text-muted"><Icon n="chat" className="size-4" />Aviso interno simulado</p>
      <p className="my-3 rounded-xl bg-sign-wash p-3 text-sm leading-relaxed text-ink">{message.text}</p>
      {last?.expires_at && <p className="mb-2 text-xs text-muted">Disponible hasta las {hour(last.expires_at)}.</p>}
      <Btn size="lg" icon="check" className="w-full" onClick={() => accept(message.token!)}>Aceptar el hueco</Btn>
    </div> : !entry || !offers ? <Loading rows={1} />
      : accepted ? <p className="text-sm text-muted">Tu plaza está confirmada. La encontrarás en Clases.</p>
      : waiting ? <p className="text-sm text-muted">Estás en espera. Si aparece una hora que encaje con tus preferencias, recibirás aquí el aviso de la autoescuela.</p>
      : hasBooking ? <p className="text-sm text-muted">Ya tienes una práctica programada.</p>
      : <Empty icon="queue" t="Si prefieres el martes o el jueves por la tarde, apúntate para recibir un aviso.">
          <Btn icon="plus" onClick={() => act(() => api.joinWaitlist(actor, sid, [2, 4], '16:00', '20:00'), 'Te has apuntado a la lista de espera')}>Apuntarme a la lista</Btn>
        </Empty>}
    {last && !message && !accepted && <p className="mt-3 border-t border-line pt-3 text-xs text-muted">Último aviso · {STATUS[last.recipient_status]?.[0] ?? last.recipient_status}</p>}
  </Card>
}

type StudentTab = 'inicio' | 'reservar' | 'clases' | 'pagos'

export function AlumnoApp({ initialTab = 'inicio', guided = false }: { initialTab?: StudentTab; guided?: boolean }) {
  const { api, actor, inbox } = useC()
  const sid = actor.role === 'alumno' ? actor.studentId : ''
  const [tab, setTab] = useState<StudentTab>(initialTab)
  const me = useData(() => api.me(actor))
  const offers = useData(() => api.myOffers(actor), [sid])
  const lessons = useData(() => api.myLessons(actor, sid), [sid])
  const offer = pendingMessage(inbox, sid, offers)
  const hasBooking = lessons?.some((l) => l.status === 'scheduled' && new Date(l.starts_at) > new Date())
  const wait = <Espera sid={sid} offers={offers} message={offer} hasBooking={hasBooking} />
  return <>
    <main className="min-h-0 flex-1 overflow-y-auto overscroll-contain">
      <AppHeader sub="Alumna · Autoescuela Demo" title={me?.first_name ?? actor.name.split(' ')[0]} badge={<PlateL />} />
      <div className="space-y-3 p-3">
        {tab === 'inicio' && <>
          {offer && wait}
          <Next sid={sid} onBook={() => setTab('reservar')} />
          <BonoRoad sid={sid} />
          <Progress sid={sid} bono={false} />
          {!offer && wait}
        </>}
        {tab === 'reservar' && <><SlotPicker studentId={sid} guided={guided} />{wait}</>}
        {tab === 'clases' && <Clases sid={sid} />}
        {tab === 'pagos' && <Pagos sid={sid} />}
      </div>
    </main>
    <TabBar value={tab} onChange={setTab} tabs={[['inicio', 'Inicio', 'home'], ['reservar', 'Reservar', 'calendar'], ['clases', 'Clases', 'clock'], ['pagos', 'Pagos', 'wallet']]} />
  </>
}
